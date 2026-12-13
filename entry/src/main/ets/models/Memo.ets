export interface Memo {
  id: string;
  title: string;
  content: string;
  isImportant: boolean;
  updatedAt: number;
}

export function isUUID(value: string): boolean {
  return /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(value);
}

export function hasMemoText(title: string, content: string): boolean {
  return title.trim().length > 0 || content.trim().length > 0;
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
        !isUUID(memo.id) || ids.has(memo.id) || typeof memo.title !== 'string' ||
        typeof memo.content !== 'string' || !hasMemoText(memo.title, memo.content) ||
        typeof memo.isImportant !== 'boolean' || !Number.isSafeInteger(memo.updatedAt)) {
        return undefined;
      }
      ids.add(memo.id);
    }
    return memos;
  } catch {
    return undefined;
  }
}

export function memoTitle(memo: Memo): string {
  return memo.title.trim() || memo.content.trim().split('\n', 1)[0].trim();
}

export function memoSummary(memo: Memo): string {
  const body = memo.content.trim();
  // 没填标题时，正文首行已经显示在卡片顶部。
  return memo.title.trim() ? body : body.slice(memoTitle(memo).length).trim();
}

export function memoDate(updatedAt: number, includeYear: boolean = false): string {
  const date = new Date(updatedAt);
  const monthDay = `${date.getMonth() + 1}月${date.getDate()}日`;
  return includeYear ? `${date.getFullYear()}年${monthDay}` : monthDay;
}
