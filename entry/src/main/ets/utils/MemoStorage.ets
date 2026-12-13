import { util } from '@kit.ArkTS';
import { hasMemoText, Memo, parseMemos } from '../models/Memo';
import { CloudSync, SyncStorage } from './CloudSync';

export class MemoStorage implements SyncStorage {
  private revision: number = 0;

  restore(): void {
    if (AppStorage.get<boolean>('memoReady')) {
      return;
    }
    PersistentStorage.persistProp('memoList', '[]');
    PersistentStorage.persistProp('syncCode', '');
    PersistentStorage.persistProp('needSync', false);
    AppStorage.setOrCreate('memoReady', true);
  }

  getMemoJson(): string {
    return AppStorage.get<string>('memoList') ?? '[]';
  }

  getSyncCode(): string {
    return AppStorage.get<string>('syncCode') ?? '';
  }

  hasPendingChange(): boolean {
    return AppStorage.get<boolean>('needSync') ?? false;
  }

  getRevision(): number {
    return this.revision;
  }

  private readMemos(): Memo[] {
    return parseMemos(this.getMemoJson()) ?? [];
  }

  save(id: string, title: string, content: string): boolean {
    if (!hasMemoText(title, content)) {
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
      isImportant: index >= 0 && memos[index].isImportant,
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

  toggleImportant(id: string): boolean {
    const memos = this.readMemos();
    const memo = memos.find((item: Memo) => item.id === id);
    if (!memo) {
      return false;
    }
    memo.isImportant = !memo.isImportant;
    memo.updatedAt = Date.now();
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
      AppStorage.set('needSync', true);
      AppStorage.set('syncCode', util.generateRandomUUID());
    }
  }

  acceptUpload(): void {
    AppStorage.set('needSync', false);
  }

  acceptDownload(memos: Memo[]): void {
    AppStorage.set('memoList', JSON.stringify(memos));
  }

  bindAfterDownload(code: string, memos: Memo[]): void {
    this.acceptDownload(memos);
    AppStorage.set('needSync', false);
    AppStorage.set('syncCode', code);
  }

  private saveLocalChange(memos: Memo[]): void {
    this.revision++;
    AppStorage.set('needSync', true);
    AppStorage.set('memoList', JSON.stringify(memos));
  }
}

export const memoStorage = new MemoStorage();
export const cloudSync = new CloudSync(memoStorage);
