import { util } from '@kit.ArkTS';
import { hasMemoText, Memo, parseMemos, validTags } from '../models/Memo';
import { CloudSync, SyncStorage } from './CloudSync';

export class MemoStorage implements SyncStorage {
  private revision: number = 0;

  restore(): void {
    if (AppStorage.get<boolean>('memoReady')) {
      return;
    }
    // 列表、同步码和待上传状态在页面绑定前一起恢复。
    PersistentStorage.persistProp('todoList', '[]');
    PersistentStorage.persistProp('todoSyncCode', '');
    PersistentStorage.persistProp('todoNeedSync', false);
    AppStorage.setOrCreate('memoReady', true);
  }

  getMemoJson(): string {
    return AppStorage.get<string>('todoList') ?? '[]';
  }

  getSyncCode(): string {
    return AppStorage.get<string>('todoSyncCode') ?? '';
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
    const memo: Memo = {
      id: id || util.generateRandomUUID(),
      title: title.trim(),
      content: content,
      tags: selected,
      isCompleted: index >= 0 && memos[index].isCompleted,
      updatedAt: Date.now()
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

  acceptUpload(): void {
    AppStorage.set('todoNeedSync', false);
  }

  acceptDownload(memos: Memo[]): void {
    AppStorage.set('todoList', JSON.stringify(memos));
  }

  bindAfterDownload(code: string, memos: Memo[]): void {
    this.acceptDownload(memos);
    AppStorage.set('todoNeedSync', false);
    AppStorage.set('todoSyncCode', code);
  }

  private saveLocalChange(memos: Memo[]): void {
    this.revision++;
    AppStorage.set('todoNeedSync', true);
    AppStorage.set('todoList', JSON.stringify(memos));
  }
}

export const memoStorage = new MemoStorage();
export const cloudSync = new CloudSync(memoStorage);
