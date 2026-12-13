import { util } from '@kit.ArkTS';
import { hasMemoText, Memo, memoSnapshot, parseMemos, validTags } from '../models/Memo';
import { CloudSync, SyncStorage } from './CloudSync';

export class MemoStorage implements SyncStorage {
  private revision: number = 0;

  restore(): void {
    if (AppStorage.get<boolean>('memoReady')) {
      return;
    }
    PersistentStorage.persistProp('todoList', '[]');
    PersistentStorage.persistProp('todoSyncCode', '');
    PersistentStorage.persistProp('todoNeedSync', false);
    // 首次保存云端快照时，只有已绑定且没有待上传修改的列表可以直接认作已同步。
    const initial = this.getSyncCode() && !this.hasPendingChange() ? memoSnapshot(this.readMemos()) : '';
    PersistentStorage.persistProp('todoSyncSnapshot', initial);
    AppStorage.setOrCreate('memoReady', true);
  }

  getMemoJson(): string {
    return AppStorage.get<string>('todoList') ?? '[]';
  }

  getSyncCode(): string {
    return AppStorage.get<string>('todoSyncCode') ?? '';
  }

  setSyncing(syncing: boolean): void {
    AppStorage.setOrCreate('todoSyncing', syncing);
  }

  hasPendingChange(): boolean {
    return AppStorage.get<boolean>('todoNeedSync') ?? false;
  }

  getRevision(): number {
    return this.revision;
  }

  private readMemos(): Memo[] {
    return parseMemos(this.getMemoJson()) ?? [];
  }

  save(id: string, title: string, content: string, tags: string[]): boolean {
    const selected = tags.length > 0 ? tags : ['daily'];
    if (!hasMemoText(title, content) || !validTags(selected)) {
      return false;
    }
    const memos = this.readMemos();
    const index = memos.findIndex((memo: Memo) => memo.id === id);
    if (id && index < 0) {
      return false;
    }
    // 同一条待办连续保存时，修改时间也要能区分前后两次内容。
    const nextTime = (memos[index]?.updatedAt ?? 0) + 1;
    const memo: Memo = {
      id: id || util.generateRandomUUID(),
      title: title.trim(),
      content: content,
      tags: selected,
      isCompleted: index >= 0 && memos[index].isCompleted,
      updatedAt: Math.max(Date.now(), Number.isSafeInteger(nextTime) ? nextTime : 0)
    };
    if (index < 0) {
      memos.push(memo);
    } else {
      memos[index] = memo;
    }
    this.saveLocalChange(memos);
    return true;
  }

  toggleCompleted(id: string): boolean {
    const memos = this.readMemos();
    const memo = memos.find((item: Memo) => item.id === id);
    if (!memo) {
      return false;
    }
    // 只改完成状态，勾选时保留在各分组中的位置。
    memo.isCompleted = !memo.isCompleted;
    this.saveLocalChange(memos);
    return true;
  }

  remove(id: string): boolean {
    const memos = this.readMemos();
    const remaining = memos.filter((memo: Memo) => memo.id !== id);
    if (remaining.length === memos.length) {
      return false;
    }
    this.saveLocalChange(remaining);
    return true;
  }

  createSyncCode(): void {
    if (!this.getSyncCode()) {
      AppStorage.set('todoNeedSync', true);
      AppStorage.set('todoSyncCode', util.generateRandomUUID());
    }
  }

  acceptUpload(uploaded: Memo[], revision: number): void {
    // 请求途中可能又有修改，只记下服务端实际确认的那份列表。
    AppStorage.set('todoSyncSnapshot', memoSnapshot(uploaded));
    if (revision === this.revision) {
      AppStorage.set('todoNeedSync', false);
    }
  }

  acceptDownload(memos: Memo[]): void {
    AppStorage.set('todoSyncSnapshot', memoSnapshot(memos));
    AppStorage.set('todoList', JSON.stringify(memos));
  }

  clearSyncSnapshot(): void {
    AppStorage.set('todoSyncSnapshot', '');
  }

  bindAfterDownload(code: string, memos: Memo[]): void {
    AppStorage.set('todoNeedSync', false);
    this.acceptDownload(memos);
    AppStorage.set('todoSyncCode', code);
  }

  clearBinding(): void {
    AppStorage.set('todoSyncCode', '');
    AppStorage.set('todoNeedSync', false);
    this.clearSyncSnapshot();
  }

  private saveLocalChange(memos: Memo[]): void {
    this.revision++;
    AppStorage.set('todoNeedSync', true);
    AppStorage.set('todoList', JSON.stringify(memos));
  }
}

export const memoStorage = new MemoStorage();
export const cloudSync = new CloudSync(memoStorage);
