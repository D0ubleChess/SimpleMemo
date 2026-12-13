import { Memo } from '../models/Memo';
import { MemoItem } from './MemoItem';
import { TagStyle } from './TagStyle';

@Component
export struct MemoGroup {
  @Require @Prop tag: TagStyle;
  @Prop items: Memo[];
  @State private collapsed: boolean = false;
  onOpen: (id: string) => void = () => {};
  onAdd: () => void = () => {};

  @Builder
  private badge(label: string = '') {
    Text(label || `${this.items.length} 项`).fontSize(12).fontWeight(FontWeight.Medium).fontColor(this.tag.ink)
      .backgroundColor(this.tag.border).borderRadius(14)
      .padding({ left: 8, right: 8, top: 3, bottom: 3 })
  }

  build() {
    Column() {
      Row({ space: 8 }) {
        Image(this.tag.icon).width(30).height(30).padding(6).fillColor(Color.White)
          .backgroundColor(this.tag.accent).borderRadius(15)
        Text(this.tag.name).fontSize(18).fontWeight(FontWeight.Bold).fontColor(this.tag.ink)
        this.badge()
        Blank()
        if (this.tag.id === 'urgent') {
          this.badge('高优先级')
        }
        Text('···').fontSize(21).fontWeight(FontWeight.Bold).fontColor('#7C8A9A')
          .maxLines(1).textAlign(TextAlign.Center).width(33).height(32)
          .accessibilityText(this.tag.name + '分组菜单')
          .bindMenu([{
            value: this.collapsed ? '展开分组' : '收起分组',
            action: () => { this.collapsed = !this.collapsed; }
          }])
      }.width('100%')

      if (!this.collapsed) {
        Column() {
          ForEach(this.items, (memo: Memo) => {
            MemoItem({ memo: memo, accent: this.tag.accent, onOpen: this.onOpen })
          }, (memo: Memo) => `${memo.id}:${memo.updatedAt}:${memo.isCompleted}`)
          Row({ space: 7 }) {
            Text('＋').fontSize(19).fontColor('#7E8C9A').width(16).textAlign(TextAlign.Center)
            Text('添加' + this.tag.name + '待办').fontSize(14).fontColor('#788594')
          }.width('100%').height(34).onClick(this.onAdd)
        }.width('100%').margin({ top: 8 })
      }
    }
    .width('100%').padding({ left: 15, right: 15, top: 13, bottom: this.collapsed ? 13 : 8 })
    .backgroundColor(this.tag.background).borderRadius(15)
    .border({ width: 1.2, color: this.tag.border })
  }
}
