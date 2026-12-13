export interface Memo {
  id: string;
  title: string;
  content: string;
  tags: string[];
  isCompleted: boolean;
  updatedAt: number;
}

export const TAG_IDS: string[] = ['daily', 'study', 'urgent'];

export function validTags(tags: string[]): boolean {
  return Array.isArray(tags) && tags.length > 0 && tags.length <= TAG_IDS.length &&
    tags.every((tag: string) => TAG_IDS.includes(tag)) && new Set<string>(tags).size === tags.length;
}

export function memosForTag(memos: Memo[], tag: string): Memo[] {
  return memos.filter((memo: Memo) => memo.tags.includes(tag));
}

export interface CompletionProgress {
  completed: number;
  percent: number;
}

export function completionProgress(memos: Memo[]): CompletionProgress {
  const completed = memos.filter((memo: Memo) => memo.isCompleted).length;
  return {
    completed: completed,
    percent: memos.length === 0 ? 0 : Math.round(completed * 100 / memos.length)
  };
}

// 保存内容或标签会改变时间，勾选只改变完成状态。
export function memoVersion(memo: Memo): string {
  return `${memo.id}:${memo.updatedAt}:${memo.isCompleted}`;
}

export function memoSnapshot(memos: Memo[]): string {
  return JSON.stringify(memos.map(memoVersion));
}

export interface SyncProgress {
  synced: number;
  allSynced: boolean;
}

export function syncProgress(memos: Memo[], snapshot: string): SyncProgress {
  // 空字符串表示尚无云端记录，"[]" 表示云端已确认空列表。
  const confirmed = new Set<string>(JSON.parse(snapshot || '[]') as string[]);
  const synced = memos.filter((memo: Memo) => confirmed.has(memoVersion(memo))).length;
  return {
    synced: synced,
    // 还要检查云端条数，否则删除未上传时会误报全部同步。
    allSynced: snapshot.length > 0 && synced === memos.length && synced === confirmed.size
  };
}

export function isUUID(value: string): boolean {
  return /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(value);
}

export function hasMemoText(title: string, content: string): boolean {
  // 同时排除换行符和复制文本时带入的不可见分隔符。
  const visible = /[^\s\u001C-\u001F\u0085]/;
  return visible.test(title) || visible.test(content);
}

// 无效的响应与有效的空列表要分开处理。
export function parseMemos(json: string): Memo[] | undefined {
  try {
    const data: Object = JSON.parse(json);
    if (!Array.isArray(data)) {
      return undefined;
    }
    const memos = data as Memo[];
    const ids = new Set<string>();
    for (const memo of memos) {
      if (memo === null || typeof memo !== 'object' || typeof memo.id !== 'string' ||
        !isUUID(memo.id) || ids.has(memo.id.toLowerCase()) || typeof memo.title !== 'string' ||
        typeof memo.content !== 'string' || !hasMemoText(memo.title, memo.content) ||
        !validTags(memo.tags) || typeof memo.isCompleted !== 'boolean' || !Number.isSafeInteger(memo.updatedAt)) {
        return undefined;
      }
      ids.add(memo.id.toLowerCase());
    }
    return memos;
  } catch {
    return undefined;
  }
}

export function memoTitle(memo: Memo): string {
  return memo.title.trim() || memo.content.trim().split('\n', 1)[0].trim();
}

export function memoDate(updatedAt: number, includeYear: boolean = false): string {
  const date = new Date(updatedAt);
  const monthDay = `${date.getMonth() + 1}月${date.getDate()}日`;
  return includeYear ? `${date.getFullYear()}年${monthDay}` : monthDay;
}
