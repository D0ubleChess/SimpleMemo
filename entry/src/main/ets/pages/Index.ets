import { FrameCallback, UIContext } from '@kit.ArkUI';
import { pasteboard } from '@kit.BasicServicesKit';
import { MemoGroup } from '../components/MemoGroup';
import { TAGS, TagStyle } from '../components/TagStyle';
import {
  CompletionProgress, completionProgress, Memo, memosForTag, parseMemos, syncProgress
} from '../models/Memo';
import { SyncResult, syncMessage } from '../utils/CloudSync';
import { cloudSync, memoStorage } from '../utils/MemoStorage';

function showToast(context: UIContext, message: string): void {
  try {
    context.getPromptAction().showToast({ message: message });
  } catch {
    // 页面离开后，提示可能来不及显示。
  }
}

class FirstMemoFrame extends FrameCallback {
  onFrame(_frameTime: number): void {}

  onIdle(_timeLeft: number): void {
    cloudSync.afterFirstFrame();
  }
}

@Entry
@Component
struct Index {
  // 首页先加载这一层，只在恢复后才创建绑定持久化键的子组件。
  @StorageProp('memoReady') private memoReady: boolean = false;

  build() {
    Column() {
      if (this.memoReady) {
        MemoHome()
      } else {
        LoadingProgress().width(28).height(28).color($r('app.color.blue'))
      }
    }.width('100%').height('100%').justifyContent(FlexAlign.Center).backgroundColor($r('app.color.paper'))
  }
}

@Component
struct MemoHome {
  @StorageLink('todoList') @Watch('refreshList') private memoJson: string = '[]';
  @StorageProp('todoSyncCode') private syncCode: string = '';
  @StorageProp('todoSyncSnapshot') @Watch('refreshSync') private snapshot: string = '';
  @StorageProp('todoSyncing') @Watch('refreshSpinner') private syncing: boolean = false;
  @State private memos: Memo[] = [];
  @State private completion: CompletionProgress = { completed: 0, percent: 0 };
  @State private allSynced: boolean = false;
  @State private spinning: boolean = false;
  private spinnerTimer: number = -1;
  @State private settingsWorking: boolean = false;
  private settings: CustomDialogController = new CustomDialogController({
    builder: SyncSettings({ working: $settingsWorking }),
    autoCancel: false,
    alignment: DialogAlignment.Center,
    onWillDismiss: (action: DismissDialogAction) => {
      if (!this.settingsWorking) {
        action.dismiss();
      }
    }
  });

  aboutToAppear(): void {
    this.refreshList();
    this.refreshSpinner();
  }

  aboutToDisappear(): void {
    clearTimeout(this.spinnerTimer);
    this.spinnerTimer = -1;
  }

  private refreshList(): void {
    this.memos = (parseMemos(this.memoJson) ?? []).sort((a: Memo, b: Memo) => b.updatedAt - a.updatedAt);
    // 同一条待办可以出现在多个分组，完成进度只统计原始列表。
    this.completion = completionProgress(this.memos);
    this.refreshSync();
  }

  private refreshSync(): void {
    this.allSynced = syncProgress(this.memos, this.snapshot).allSynced;
  }

  private refreshSpinner(): void {
    // 快速请求也让动画显示半秒，只控制图标，不延迟网络或写入。
    if (this.spinnerTimer !== -1) {
      return;
    }
    this.spinning = this.syncing;
    if (this.spinning) {
      this.spinnerTimer = setTimeout(() => {
        this.spinnerTimer = -1;
        this.spinning = this.syncing;
      }, 500);
    }
  }

  private async openMemo(id: string = '', tag: string = ''): Promise<void> {
    try {
      await this.getUIContext().getRouter().pushUrl({ url: 'pages/MemoDetail', params: { id: id, tag: tag } });
    } catch {
      showToast(this.getUIContext(), '打开备忘录失败');
    }
  }

  private async manualSync(): Promise<void> {
    if (this.spinning) {
      return;
    }
    const result = await cloudSync.sync();
    showToast(this.getUIContext(), syncMessage(result));
  }

  @Builder
  private syncButton() {
    Button() {
      Row({ space: 5 }) {
        if (this.spinning) {
          LoadingProgress().width(22).height(22).color($r('app.color.blue')).accessibilityText('同步中')
        } else if (this.allSynced) {
          Image($r('app.media.cloud_done')).width(22).height(22).objectFit(ImageFit.Contain)
            .accessibilityText('已全部同步')
        }
        Text(this.syncCode && !this.spinning && !this.allSynced ? '待同步' : '同步')
          .fontSize(15).fontWeight(FontWeight.Medium).fontColor($r('app.color.blue'))
      }
    }.height(44).constraintSize({ minWidth: 88 }).padding({ left: 15, right: 15 })
    .backgroundColor($r('app.color.blue_tint'))
    .hitTestBehavior(this.spinning ? HitTestMode.None : HitTestMode.Default)
    .onClick(() => { this.manualSync(); })
  }

  @Builder
  private summary() {
    Row({ space: 6 }) {
      Image($r('app.media.memo_list')).width(19).height(19)
      Text(`共 ${this.memos.length} 条待办`).fontSize(15).fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.ink')).layoutWeight(1)
      Text(`已完成 ${this.completion.completed} 项（${this.completion.percent}%）`)
        .fontSize(14).fontColor($r('app.color.ink'))
      Progress({ value: this.completion.percent, total: 100, type: ProgressType.Ring })
        .width(22).height(22).style({ strokeWidth: 4 }).color('#28B37A').backgroundColor('#DFE5ED')
    }.width('100%').constraintSize({ minHeight: 44 }).padding({ left: 14, right: 14, top: 8, bottom: 8 })
    .backgroundColor($r('app.color.card')).borderRadius(13)
  }

  build() {
    Column({ space: 12 }) {
      Row({ space: 4 }) {
        Text('备忘录').fontSize(32).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink')).layoutWeight(1)
        this.syncButton()
        Button('设置')
          .height(44).fontSize(15).fontColor($r('app.color.blue')).backgroundColor(Color.Transparent)
          .onClick(() => { this.settings.open(); })
      }.width('100%')

      this.summary()

      Scroll() {
        Column({ space: 12 }) {
          ForEach(TAGS, (tag: TagStyle) => {
            MemoGroup({
              tag: tag,
              items: memosForTag(this.memos, tag.id),
              onOpen: (id: string) => { this.openMemo(id); },
              onAdd: () => { this.openMemo('', tag.id); }
            })
          }, (tag: TagStyle) => tag.id)
        }.width('100%').padding({ top: 4, bottom: 4 })
      }.width('100%').layoutWeight(1).align(Alignment.TopStart).scrollBar(BarState.Off)

      Row() {
        Blank()
        Button('＋ 新建')
          .height(50).padding({ left: 24, right: 24 }).fontSize(16).fontWeight(FontWeight.Medium)
          .backgroundColor($r('app.color.blue')).onClick(() => { this.openMemo(); })
      }.width('100%')
    }
    .width('100%').height('100%').padding({ left: 20, right: 20, top: 14, bottom: 16 })
    .onAppear(() => { this.getUIContext().postFrameCallback(new FirstMemoFrame()); })
  }
}

@CustomDialog
struct SyncSettings {
  controller?: CustomDialogController;
  @StorageProp('todoSyncCode') private syncCode: string = '';
  @StorageProp('todoSyncing') private syncing: boolean = false;
  @Link working: boolean;
  @State private enteredCode: string = '';
  @State private enteringCode: boolean = false;

  private async createCode(): Promise<void> {
    this.working = true;
    memoStorage.createSyncCode();
    const result = await cloudSync.sync();
    this.working = false;
    showToast(this.getUIContext(), syncMessage(result));
  }

  private async confirmAction(title: string, message: string, action: string): Promise<boolean> {
    try {
      const answer = await this.getUIContext().getPromptAction().showDialog({
        title: title,
        message: message,
        buttons: [
          { text: '取消', color: '#4D5D71' },
          { text: action, color: '#B42B3A' }
        ]
      });
      return answer.index === 1;
    } catch {
      return false;
    }
  }

  private confirmOverwrite(count: number): Promise<boolean> {
    const message = count === 0 ? '云端列表为空，继续将清空本机待办。' :
      `云端的 ${count} 条待办将替换本机全部待办。`;
    return this.confirmAction(this.syncCode ? '更换同步码？' : '覆盖本机备忘录？',
      message + '未上传的修改将丢失。' + (this.syncCode ? '原同步码的云端数据会保留。' : ''),
      this.syncCode ? '确认更换' : '覆盖并下载');
  }

  private cancelInput(): void {
    this.getUIContext().getFocusController().clearFocus();
    this.enteredCode = '';
    this.enteringCode = false;
  }

  private async download(): Promise<void> {
    this.getUIContext().getFocusController().clearFocus();
    this.working = true;
    const switching = this.syncCode.length > 0;
    const result = await cloudSync.connect(this.enteredCode, (count: number) => this.confirmOverwrite(count));
    if (result === SyncResult.Downloaded) {
      this.cancelInput();
    }
    this.working = false;
    showToast(this.getUIContext(), switching && result === SyncResult.Downloaded ? '已更换同步码并下载待办' :
      syncMessage(result));
  }

  private async unbind(): Promise<void> {
    this.working = true;
    const confirmed = await this.confirmAction('解除绑定？',
      '此设备将停止同步，本机待办和云端数据都会保留。重新绑定需要原同步码，请先复制保存。', '解除绑定');
    if (confirmed) {
      showToast(this.getUIContext(), syncMessage(cloudSync.unbind()));
    }
    this.working = false;
  }

  private async copyCode(): Promise<void> {
    let message = '同步码已复制';
    try {
      const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, this.syncCode);
      const property = data.getProperty();
      property.shareOption = pasteboard.ShareOption.LOCALDEVICE;
      data.setProperty(property);
      await pasteboard.getSystemPasteboard().setData(data);
    } catch {
      message = '复制失败，请长按同步码选择文本';
    }
    showToast(this.getUIContext(), message);
  }

  build() {
    Column({ space: 12 }) {
      Text(this.enteringCode && this.syncCode ? '更换同步码' : '同步码')
        .fontSize(22).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))

      if (this.enteringCode) {
        if (this.syncCode) {
          Text('输入另一台设备的同步码。验证成功后，确认更换才会替换本机待办。')
            .fontSize(14).lineHeight(21).fontColor($r('app.color.secondary_text'))
        }
        TextInput({ placeholder: this.syncCode ? '输入或粘贴新同步码' : '输入或粘贴已有同步码', text: this.enteredCode })
          .width('100%').height(48).fontSize(15).backgroundColor($r('app.color.card'))
          .enabled(!this.working).onChange((value: string) => { this.enteredCode = value; })
        Button(this.working ? '正在读取' : (this.syncCode ? '验证新同步码' : '下载备忘录'))
          .width('100%').height(44).backgroundColor($r('app.color.blue'))
          .enabled(!this.working && !this.syncing).onClick(() => { this.download(); })
      } else if (this.syncCode) {
        Text(this.syncCode)
          .fontSize(15).fontColor($r('app.color.ink')).wordBreak(WordBreak.BREAK_ALL)
          .copyOption(CopyOptions.LocalDevice).padding(12).width('100%')
          .backgroundColor($r('app.color.card')).borderRadius(10)
        Text('更换或解绑前，请先保存当前同步码。')
          .fontSize(14).lineHeight(21).fontColor($r('app.color.secondary_text'))
        Button('复制同步码')
          .width('100%').height(44).backgroundColor($r('app.color.blue'))
          .onClick(() => { this.copyCode(); })
        Row({ space: 10 }) {
          Button('更换同步码')
            .layoutWeight(1).height(44).fontSize(15)
            .fontColor($r('app.color.blue')).backgroundColor($r('app.color.blue_tint'))
            .onClick(() => { this.enteringCode = true; })
          Button('解除绑定')
            .layoutWeight(1).height(44).fontSize(15)
            .fontColor($r('app.color.danger')).backgroundColor('#FFF0F1')
            .onClick(() => { this.unbind(); })
        }.width('100%').enabled(!this.working && !this.syncing)
      } else {
        Text('用同一个同步码，在另一台设备上下载备忘录。')
          .fontSize(14).lineHeight(21).fontColor($r('app.color.secondary_text'))
        Button('创建同步码')
          .width('100%').height(44).backgroundColor($r('app.color.blue'))
          .enabled(!this.working).onClick(() => { this.createCode(); })
        Button('输入已有同步码')
          .width('100%').height(44).fontColor($r('app.color.blue')).backgroundColor($r('app.color.blue_tint'))
          .enabled(!this.working).onClick(() => { this.enteringCode = true; })
      }

      Button(this.enteringCode ? '取消' : '关闭')
        .width('100%').height(44).fontColor($r('app.color.secondary_text')).backgroundColor(Color.Transparent)
        .enabled(!this.working).onClick(() => {
          if (this.enteringCode) {
            this.cancelInput();
          } else {
            this.controller?.close();
          }
        })
    }.alignItems(HorizontalAlign.Start).padding(22)
  }
}
