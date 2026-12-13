import { hasMemoText, Memo, memoDate, parseMemos } from '../models/Memo';
import { TAGS, TagStyle } from '../components/TagStyle';
import { cloudSync, memoStorage } from '../utils/MemoStorage';

interface MemoRouteParams {
  id: string;
  tag: string;
}

@Entry
@Component
struct MemoDetail {
  @StorageLink('todoList') @Watch('refreshMemo') private memoJson: string = '[]';
  @State private current: Memo | undefined = undefined;
  @State private editing: boolean = false;
  @State private draftTitle: string = '';
  @State private draftContent: string = '';
  @State private draftTags: string[] = [];
  @State private inputError: string = '';
  private memoId: string = '';
  private editStartedAt: number = 0;

  aboutToAppear(): void {
    const params = this.getUIContext().getRouter().getParams() as MemoRouteParams | undefined;
    this.memoId = params?.id ?? '';
    this.editing = !this.memoId;
    if (this.editing && params?.tag) {
      this.draftTags = [params.tag];
    }
    this.refreshMemo();
  }

  private refreshMemo(): void {
    this.current = parseMemos(this.memoJson)?.find((memo: Memo) => memo.id === this.memoId);
  }

  private beginEdit(): void {
    if (this.current) {
      this.editStartedAt = this.current.updatedAt;
      this.draftTitle = this.current.title;
      this.draftContent = this.current.content;
      this.draftTags = this.current.tags.slice();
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
      this.draftTags = [];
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
    if (this.current && this.current.updatedAt !== this.editStartedAt) {
      this.inputError = '这条备忘录已在其他设备更新，请复制草稿后取消并重新编辑';
      return;
    }
    if (!memoStorage.save(this.memoId, this.draftTitle, this.draftContent, this.draftTags)) {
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

  private toggleTag(tag: string): void {
    this.draftTags = this.draftTags.includes(tag)
      ? this.draftTags.filter((item: string) => item !== tag)
      : this.draftTags.concat(tag);
  }

  private toggleCompleted(): void {
    if (memoStorage.toggleCompleted(this.memoId)) {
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
        Button(this.current.isCompleted ? '标为未完成' : '标为完成')
          .height(44).fontSize(15).fontColor($r('app.color.blue')).backgroundColor($r('app.color.blue_tint'))
          .onClick(() => { this.toggleCompleted(); })
        Button('编辑').height(44).fontSize(15).backgroundColor($r('app.color.blue'))
          .onClick(() => { this.beginEdit(); })
      }
    }.width('100%')
  }

  @Builder
  private tagPicker() {
    Row({ space: 8 }) {
      ForEach(TAGS, (tag: TagStyle) => {
        Row({ space: 5 }) {
          Image(tag.icon).width(18).height(18).fillColor(tag.accent)
          Text(tag.name).fontSize(15).fontWeight(FontWeight.Medium).fontColor(tag.ink)
          if (this.draftTags.includes(tag.id)) {
            Text('✓').fontSize(15).fontWeight(FontWeight.Bold).fontColor(tag.ink)
          }
        }
        .layoutWeight(1).height(40).justifyContent(FlexAlign.Center)
        .borderRadius(20).backgroundColor(tag.background)
        .border({ width: this.draftTags.includes(tag.id) ? 2 : 1, color: tag.accent })
        .accessibilityText(tag.name + (this.draftTags.includes(tag.id) ? '，已选中' : '，未选中'))
        .onClick(() => { this.toggleTag(tag.id); })
      }, (tag: TagStyle) => tag.id)
    }.width('100%')
    Text('可多选，未选择时默认归入日常').fontSize(13).fontColor('#737F90')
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
      Text('标签').fontSize(14).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink')).margin({ top: 8 })
      this.tagPicker()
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
          Text(this.current.isCompleted ? '已完成' : '未完成').fontSize(14).fontColor($r('app.color.blue'))
        }.width('100%')
        Row({ space: 8 }) {
          ForEach(TAGS, (tag: TagStyle) => {
            if (this.current?.tags.includes(tag.id)) {
              Row({ space: 4 }) {
                Image(tag.icon).width(15).height(15).fillColor(tag.accent)
                Text(tag.name).fontSize(13).fontColor(tag.ink)
              }.backgroundColor(tag.background).borderRadius(16)
              .padding({ left: 10, right: 10, top: 5, bottom: 5 })
            }
          }, (tag: TagStyle) => tag.id)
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
