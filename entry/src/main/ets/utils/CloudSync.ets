/* 云同步相关实现 */
import { http } from '@kit.NetworkKit';
import { isUUID, Memo, parseMemos } from '../models/Memo';
import { MEMO_ENDPOINT } from './SyncConfig';

export enum SyncResult {
  Uploaded,
  Downloaded,
  Unbound,
  Unconfigured,
  InvalidCode,
  SameCode,
  NotFound,
  Busy,
  Changed,
  Cancelled,
  Failed
}

export function syncMessage(result: SyncResult): string {
  switch (result) {
    case SyncResult.Uploaded: return '备忘录已上传';
    case SyncResult.Downloaded: return '备忘录已下载';
    case SyncResult.Unbound: return '已解除绑定，本机待办已保留';
    case SyncResult.Unconfigured: return '请先在设置中配置同步码';
    case SyncResult.InvalidCode: return '请输入完整的同步码';
    case SyncResult.SameCode: return '已绑定此同步码';
    case SyncResult.NotFound: return '未找到该同步码对应的数据';
    case SyncResult.Busy: return '同步正在进行，请稍后再试';
    case SyncResult.Changed: return '本机内容刚有修改，请重新确认下载';
    case SyncResult.Cancelled: return '已取消下载';
    default: return '同步失败，本机内容已保留';
  }
}

export interface SyncStorage {
  getMemoJson(): string;
  getSyncCode(): string;
  setSyncing(syncing: boolean): void;
  hasPendingChange(): boolean;
  getRevision(): number;
  acceptUpload(uploaded: Memo[], revision: number): void;
  acceptDownload(memos: Memo[]): void;
  clearSyncSnapshot(): void;
  bindAfterDownload(code: string, memos: Memo[]): void;
  clearBinding(): void;
}

interface MemoResponse {
  status: number;
  body: string;
}

type ConfirmDownload = (count: number) => Promise<boolean>;

async function requestMemos(method: 'GET' | 'PUT', code: string, body?: string): Promise<MemoResponse> {
  const request = http.createHttp();
  try {
    const options: http.HttpRequestOptions = {
      method: method === 'PUT' ? http.RequestMethod.PUT : http.RequestMethod.GET,
      header: { 'X-Sync-Code': code, 'Content-Type': 'application/json' },
      expectDataType: http.HttpDataType.STRING,
      usingCache: false,
      connectTimeout: 4000,
      readTimeout: 6000
    };
    if (method === 'PUT') {
      options.extraData = body;
    }
    const response = await request.request(MEMO_ENDPOINT, options);
    return {
      status: response.responseCode,
      body: typeof response.result === 'string' ? response.result : ''
    };
  } catch {
    return { status: 0, body: '' };
  } finally {
    request.destroy();
  }
}

interface UploadReply {
  ok: boolean;
}

export class CloudSync {
  private running?: Promise<SyncResult>;
  private firstForegroundSeen: boolean = false;
  private localDataShown: boolean = false;
  private storage: SyncStorage;

  constructor(storage: SyncStorage) {
    this.storage = storage;
  }

  afterFirstFrame(): void {
    if (!this.localDataShown) {
      this.localDataShown = true;
      this.sync();
    }
  }

  onForeground(): void {
    // 冷启动由首帧触发同步，首次前台事件只作记录。
    if (!this.firstForegroundSeen) {
      this.firstForegroundSeen = true;
    } else if (this.localDataShown) {
      this.sync();
    }
  }

  sync(): Promise<SyncResult> {
    if (this.running) {
      return this.running;
    }
    const code = this.storage.getSyncCode();
    if (!code) {
      return Promise.resolve(SyncResult.Unconfigured);
    }
    return this.start(() => this.syncLatest(code));
  }

  connect(input: string, confirm: ConfirmDownload): Promise<SyncResult> {
    const code = input.trim().toLowerCase();
    if (!isUUID(code)) {
      return Promise.resolve(SyncResult.InvalidCode);
    }
    if (this.running) {
      return Promise.resolve(SyncResult.Busy);
    }
    if (code === this.storage.getSyncCode().toLowerCase()) {
      return Promise.resolve(SyncResult.SameCode);
    }
    return this.start(() => this.downloadForConnection(code, confirm));
  }

  unbind(): SyncResult {
    if (this.running) {
      return SyncResult.Busy;
    }
    if (!this.storage.getSyncCode()) {
      return SyncResult.Unconfigured;
    }
    this.storage.clearBinding();
    return SyncResult.Unbound;
  }

  private start(task: () => Promise<SyncResult>): Promise<SyncResult> {
    // 手动和自动同步共用状态，连续上传时等最后一次请求结束再停转。
    this.running = Promise.resolve().then(task).finally(() => {
      this.running = undefined;
      this.storage.setSyncing(false);
    });
    this.storage.setSyncing(true);
    return this.running;
  }

  private async syncLatest(code: string): Promise<SyncResult> {
    let revision: number;
    let result: SyncResult;
    do {
      revision = this.storage.getRevision();
      result = await this.syncOnce(code, revision);
      // 有新修改就上传最新快照。请求失败且无新修改时，等下一次触发。
    } while (this.storage.getRevision() !== revision);
    return result;
  }

  private async syncOnce(code: string, revision: number): Promise<SyncResult> {
    try {
      if (this.storage.hasPendingChange()) {
        const body = this.storage.getMemoJson();
        const uploaded = parseMemos(body);
        if (!uploaded) {
          return SyncResult.Failed;
        }
        const response = await requestMemos('PUT', code, body);
        if (response.status !== 200 || (JSON.parse(response.body) as UploadReply)?.ok !== true) {
          return SyncResult.Failed;
        }
        this.storage.acceptUpload(uploaded, revision);
        return SyncResult.Uploaded;
      }

      const response = await requestMemos('GET', code);
      if (response.status === 404) {
        this.storage.clearSyncSnapshot();
        return SyncResult.NotFound;
      }
      if (response.status !== 200) {
        return SyncResult.Failed;
      }
      const memos = parseMemos(response.body);
      if (!memos) {
        return SyncResult.Failed;
      }
      if (this.storage.getRevision() !== revision) {
        return SyncResult.Changed;
      }
      this.storage.acceptDownload(memos);
      return SyncResult.Downloaded;
    } catch {
      return SyncResult.Failed;
    }
  }

  private async downloadForConnection(code: string, confirm: ConfirmDownload): Promise<SyncResult> {
    try {
      const revision = this.storage.getRevision();
      const response = await requestMemos('GET', code);
      if (response.status !== 200) {
        return response.status === 404 ? SyncResult.NotFound : SyncResult.Failed;
      }
      const memos = parseMemos(response.body);
      if (!memos) {
        return SyncResult.Failed;
      }
      if (this.storage.getRevision() !== revision) {
        return SyncResult.Changed;
      }
      const local = parseMemos(this.storage.getMemoJson());
      // 更换已绑定的同步码时，即使本机列表为空，也要先确认。
      if ((this.storage.getSyncCode() || !local || local.length > 0) && !await confirm(memos.length)) {
        return SyncResult.Cancelled;
      }
      if (this.storage.getRevision() !== revision) {
        return SyncResult.Changed;
      }
      this.storage.bindAfterDownload(code, memos);
      return SyncResult.Downloaded;
    } catch {
      return SyncResult.Failed;
    }
  }
}
