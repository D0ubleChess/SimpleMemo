import { hasMemoText, Memo, memoDate, parseMemos } from '../models/Memo';
import { cloudSync, memoStorage } from '../utils/MemoStorage';

interface MemoRouteParams {
  id: string;
}

@Entry
@Component
struct MemoDetail {
  @StorageLink('memoList') @Watch('refreshMemo') private memoJson: string = '[]';
  @State private current: Memo | undefined = undefined;
  @State private editing: boolean = false;
  @State private draftTitle: string = '';
  @State private draftContent: string = '';
  @State private inputError: string = '';
  private memoId: string = '';

  aboutToAppear(): void {
    const params = this.getUIContext().getRouter().getParams() as MemoRouteParams | undefined;
    this.memoId = params?.id ?? '';
    this.editing = !this.memoId;
    this.refreshMemo();
  }

  private refreshMemo(): void {
    this.current = parseMemos(this.memoJson)?.find((memo: Memo) => memo.id === this.memoId);
  }

  private beginEdit(): void {
    if (this.current) {
      this.draftTitle = this.current.title;
      this.draftContent = this.current.content;
      this.inputError = '';
      this.editing = true;
    }
  }

  private cancelEdit(): void {
    if (!this.memoId) {
      this.getUIContext().getRouter().back();
    } else {
      this.draftTitle = '';
      this.draftContent = '';
      this.editing = false;
    }
  }

  onBackPress(): boolean {
    if (this.editing && this.memoId) {
      this.cancelEdit();
      return true;
    }
    return false;
  }

  private save(): void {
    if (!hasMemoText(this.draftTitle, this.draftContent)) {
      this.inputError = '请填写标题或正文';
      return;
    }
    if (!memoStorage.save(this.memoId, this.draftTitle, this.draftContent)) {
      this.inputError = '这条备忘录已被删除';
      return;
    }
    cloudSync.sync();
    this.getUIContext().getFocusController().clearFocus();
    if (!this.memoId) {
      this.getUIContext().getRouter().back();
    } else {
      this.editing = false;
    }
  }

  private toggleImportant(): void {
    if (memoStorage.toggleImportant(this.memoId)) {
      cloudSync.sync();
    }
  }

  private async confirmDelete(): Promise<void> {
    const prompt = this.getUIContext().getPromptAction();
    try {
      const answer = await prompt.showDialog({
        title: '删除备忘录？',
        message: '删除后无法恢复。',
        buttons: [
          { text: '取消', color: '#4D5D71' },
          { text: '删除', color: '#B42B3A' }
        ]
      });
      if (answer.index === 1) {
        if (memoStorage.remove(this.memoId)) {
          cloudSync.sync();
        }
        this.getUIContext().getRouter().back();
      }
    } catch {
      // 点对话框外部或按返回键时，原备忘录不变。
    }
  }

  @Builder
  private memoActions() {
    Row({ space: 6 }) {
      Button(this.editing ? '取消' : '返回')
        .height(44).fontSize(15).fontColor($r('app.color.blue')).backgroundColor(Color.Transparent)
        .onClick(() => {
          if (this.editing) {
            this.cancelEdit();
          } else {
            this.getUIContext().getRouter().back();
          }
        })
      Blank()
      if (this.editing) {
        Button('保存').height(44).fontSize(15).backgroundColor($r('app.color.blue'))
          .onClick(() => { this.save(); })
      } else if (this.current) {
        Button(this.current.isImportant ? '取消重要' : '标为重要')
          .height(44).fontSize(15).fontColor($r('app.color.blue')).backgroundColor($r('app.color.blue_tint'))
          .onClick(() => { this.toggleImportant(); })
        Button('编辑').height(44).fontSize(15).backgroundColor($r('app.color.blue'))
          .onClick(() => { this.beginEdit(); })
      }
    }.width('100%')
  }

  @Builder
  private editor() {
    Column({ space: 10 }) {
      Text(this.memoId ? '编辑备忘录' : '新建备忘录')
        .fontSize(28).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink')).margin({ bottom: 6 })
      if (this.inputError) {
        Text(this.inputError).fontSize(14).fontColor($r('app.color.danger'))
      }
      Text('标题').fontSize(14).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
      TextInput({ placeholder: '输入标题', text: this.draftTitle })
        .width('100%').height(50).fontSize(17).fontColor($r('app.color.ink'))
        .backgroundColor($r('app.color.card')).borderRadius(12)
        .onChange((value: string) => {
          this.draftTitle = value;
          this.inputError = '';
        })
      Text('正文').fontSize(14).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink')).margin({ top: 8 })
      TextArea({ placeholder: '输入正文', text: this.draftContent })
        .width('100%').height(280).fontSize(17).lineHeight(26).fontColor($r('app.color.ink'))
        .backgroundColor($r('app.color.card')).borderRadius(12)
        .onChange((value: string) => {
          this.draftContent = value;
          this.inputError = '';
        })
    }.width('100%').alignItems(HorizontalAlign.Start).padding({ bottom: 16 })
  }

  @Builder
  private detail() {
    Column({ space: 12 }) {
      if (this.current) {
        if (this.current.title.trim()) {
          Text(this.current.title).fontSize(28).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
        }
        Row({ space: 10 }) {
          Text(memoDate(this.current.updatedAt, true)).fontSize(14).fontColor($r('app.color.secondary_text'))
          if (this.current.isImportant) {
            Text('★ 重要').fontSize(13).fontWeight(FontWeight.Medium).fontColor($r('app.color.blue'))
          }
        }.width('100%')
        if (this.current.content) {
          Text(this.current.content).width('100%').fontSize(17).lineHeight(27).fontColor($r('app.color.ink'))
        }
      } else {
        Text('这条备忘录已被删除').fontSize(17).fontColor($r('app.color.secondary_text'))
      }
    }.width('100%').alignItems(HorizontalAlign.Start).padding({ bottom: 16 })
  }

  build() {
    Column({ space: 14 }) {
      this.memoActions()
      Scroll() {
        if (this.editing) {
          this.editor()
        } else {
          this.detail()
        }
      }.width('100%').layoutWeight(1).align(Alignment.TopStart)

      if (!this.editing && this.current) {
        Button('删除备忘录')
          .width('100%').height(46).fontSize(15).fontColor($r('app.color.danger'))
          .backgroundColor($r('app.color.card')).onClick(() => { this.confirmDelete(); })
      }
    }
    .width('100%').height('100%').padding({ left: 20, right: 20, top: 14, bottom: 16 })
    .backgroundColor($r('app.color.paper'))
  }
}
