import { Memo, memoDate, memoSummary, memoTitle } from '../models/Memo';

@Component
export struct MemoItem {
  @Prop memo: Memo;

  build() {
    Column({ space: 8 }) {
      Row({ space: 8 }) {
        Text(memoTitle(this.memo))
          .fontSize(17).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
        Text(memoDate(this.memo.updatedAt))
          .fontSize(13).fontColor($r('app.color.secondary_text'))
      }.width('100%')

      if (this.memo.isImportant) {
        Text('★ 重要')
          .fontSize(12).fontWeight(FontWeight.Medium).fontColor($r('app.color.blue'))
          .backgroundColor($r('app.color.blue_tint')).borderRadius(8)
          .padding({ left: 8, right: 8, top: 3, bottom: 3 })
      }

      if (memoSummary(this.memo)) {
        Text(memoSummary(this.memo))
          .fontSize(14).lineHeight(21).fontColor($r('app.color.secondary_text'))
          .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
      }
    }
    .alignItems(HorizontalAlign.Start).width('100%').padding(16)
    .backgroundColor($r('app.color.card')).borderRadius(16)
  }
}
