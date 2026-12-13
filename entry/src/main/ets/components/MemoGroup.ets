import { Memo } from '../models/Memo';
import { MemoItem } from './MemoItem';
import { TagStyle } from './TagStyle';

@Component
export struct MemoGroup {
  @Require @Prop tag: TagStyle;
  @Prop items: Memo[];
  @State private expanded: boolean = false;
  onOpen: (id: string) => void = () => {};
  onAdd: () => void = () => {};

  aboutToAppear(): void {
    this.expanded = this.tag.id === 'urgent';
  }

  private progress(): string {
    if (this.items.length === 0) {
      return '0 项';
    }
    const completed = this.items.filter((memo: Memo) => memo.isCompleted).length;
    return `${completed}/${this.items.length} 已完成`;
  }

  @Builder
  private badge(label: string = '') {
    Text(label || this.progress()).fontSize(12).fontWeight(FontWeight.Medium).fontColor(this.tag.ink)
      .backgroundColor(this.tag.border).borderRadius(14)
      .padding({ left: 8, right: 8, top: 3, bottom: 3 })
  }

  @Builder
  private header() {
    Row({ space: 8 }) {
      Image(this.tag.icon).width(30).height(30).padding(6).fillColor(Color.White)
        .backgroundColor(this.tag.accent).borderRadius(15)
      Text(this.tag.name).fontSize(18).fontWeight(FontWeight.Bold).fontColor(this.tag.ink)
      this.badge()
      Blank()
      if (this.tag.id === 'urgent') {
        this.badge('高优先级')
      }
      if (this.items.length > 1) {
        Image($r('app.media.group_arrow')).width(22).height(22).fillColor('#778596')
          .rotate({ angle: this.expanded ? 180 : 0 })
      }
    }.width('100%').constraintSize({ minHeight: 38 })
    .accessibilityGroup(true)
    .accessibilityText(this.tag.name + '，' + this.progress() +
      (this.items.length > 1 ? (this.expanded ? '，收起待办事项' : '，展开待办事项') : ''))
    .enabled(this.items.length > 1)
    .onClick(() => { this.expanded = !this.expanded; })
  }

  build() {
    Column() {
      this.header()
      if (this.items.length === 0) {
        Text('无待办事项').width('100%').fontSize(15).fontColor('#637080').height(32)
      } else {
        ForEach(this.expanded ? this.items : this.items.slice(0, 1), (memo: Memo) => {
          MemoItem({ memo: memo, accent: this.tag.accent, onOpen: this.onOpen })
        }, (memo: Memo) => `${memo.id}:${memo.updatedAt}:${memo.isCompleted}`)
      }
      Row({ space: 7 }) {
        Text('＋').fontSize(19).width(16).textAlign(TextAlign.Center).fontColor('#748597')
        Text('快速添加' + this.tag.name + '待办…').fontSize(14).fontColor('#67788B')
      }.width('100%').height(34).onClick(this.onAdd)
    }
    .width('100%').padding({ left: 15, right: 15, top: 9, bottom: 7 })
    .backgroundColor(this.tag.background).borderRadius(15)
    .border({ width: 1.2, color: this.tag.border })
  }
}
