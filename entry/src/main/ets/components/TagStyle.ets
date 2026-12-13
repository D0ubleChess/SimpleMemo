export interface TagStyle {
  id: string;
  name: string;
  icon: Resource;
  accent: string;
  ink: string;
  background: string;
  border: string;
}

// 列表、编辑页和详情页共用同一套标签样式。
export const TAGS: TagStyle[] = [
  {
    id: 'daily', name: '日常', icon: $r('app.media.tag_daily'),
    accent: '#32AD68', ink: '#207C48', background: '#EFFAF3', border: '#D8F3E3'
  },
  {
    id: 'study', name: '学习', icon: $r('app.media.tag_study'),
    accent: '#3265E5', ink: '#294FB6', background: '#EFF5FF', border: '#DCE9FD'
  },
  {
    id: 'urgent', name: '紧急', icon: $r('app.media.tag_urgent'),
    accent: '#E43D3D', ink: '#BB3030', background: '#FFF2F2', border: '#FBDCDC'
  }
];
