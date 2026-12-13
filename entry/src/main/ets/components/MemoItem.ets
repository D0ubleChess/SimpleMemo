import { Memo, memoTitle } from '../models/Memo';
import { cloudSync, memoStorage } from '../utils/MemoStorage';

@Component
export struct MemoItem {
  @Prop memo: Memo;
  accent: string = '';
  onOpen: (id: string) => void = () => {};

  build() {
    Row({ space: 7 }) {
      Checkbox()
        .shape(CheckBoxShape.ROUNDED_SQUARE)
        .width(16).height(16).margin(0)
        .select(this.memo.isCompleted)
        .selectedColor(this.accent).unselectedColor('#A6B1BD')
        .responseRegion({ x: -10, y: -8, width: 32, height: 32 })
        .accessibilityText(memoTitle(this.memo))
        .onChange((checked: boolean) => {
          if (checked !== this.memo.isCompleted && memoStorage.toggleCompleted(this.memo.id)) {
            cloudSync.sync();
          }
        })
      Text(memoTitle(this.memo))
        .fontSize(15).fontColor(this.memo.isCompleted ? '#637080' : '#131A22')
        .decoration({ type: this.memo.isCompleted ? TextDecorationType.LineThrough : TextDecorationType.None })
        .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        .layoutWeight(1).constraintSize({ minHeight: 32 })
        .onClick(() => { this.onOpen(this.memo.id); })
    }.width('100%')
  }
}
