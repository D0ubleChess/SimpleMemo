import { FrameCallback, UIContext } from '@kit.ArkUI';
import { pasteboard } from '@kit.BasicServicesKit';
import { MemoItem } from '../components/MemoItem';
import { Memo, parseMemos } from '../models/Memo';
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
  @StorageLink('memoList') @Watch('refreshList') private memoJson: string = '[]';
  @StorageLink('syncCode') private syncCode: string = '';
  @StorageLink('needSync') private needSync: boolean = false;
  @State private memos: Memo[] = [];
  @State private syncing: boolean = false;
  @State private settingsWorking: boolean = false;
  private listVersion: number = 0;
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
  }

  private refreshList(): void {
    this.listVersion++;
    this.memos = (parseMemos(this.memoJson) ?? []).sort((a: Memo, b: Memo) => b.updatedAt - a.updatedAt);
  }

  private async openMemo(id: string = ''): Promise<void> {
    try {
      await this.getUIContext().getRouter().pushUrl({ url: 'pages/MemoDetail', params: { id: id } });
    } catch {
      showToast(this.getUIContext(), '打开备忘录失败');
    }
  }

  private async manualSync(): Promise<void> {
    this.syncing = true;
    const result = await cloudSync.sync();
    this.syncing = false;
    showToast(this.getUIContext(), syncMessage(result));
  }

  build() {
    Column({ space: 12 }) {
      Row({ space: 4 }) {
        Text('备忘录').fontSize(32).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink')).layoutWeight(1)
        Button(this.syncing ? '同步中' : '同步')
          .height(44).fontSize(15).fontColor($r('app.color.blue')).backgroundColor($r('app.color.blue_tint'))
          .enabled(!this.syncing).onClick(() => { this.manualSync(); })
        Button('设置')
          .height(44).fontSize(15).fontColor($r('app.color.blue')).backgroundColor(Color.Transparent)
          .onClick(() => { this.settings.open(); })
      }.width('100%')

      if (this.syncCode && this.needSync) {
        Text('有待上传的修改').fontSize(13).fontColor($r('app.color.secondary_text')).width('100%')
      }

      if (this.memos.length === 0) {
        Column({ space: 8 }) {
          Text('还没有备忘录').fontSize(20).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
          Text('点右下角新建').fontSize(14).fontColor($r('app.color.secondary_text'))
        }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
      } else {
        List({ space: 10 }) {
          ForEach(this.memos, (memo: Memo) => {
            ListItem() {
              MemoItem({ memo: memo })
            }.onClick(() => { this.openMemo(memo.id); })
          }, (memo: Memo) => `${memo.id}:${this.listVersion}`)
        }.width('100%').layoutWeight(1).edgeEffect(EdgeEffect.Spring)
      }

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
  @StorageLink('syncCode') private syncCode: string = '';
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

  private async confirmOverwrite(): Promise<boolean> {
    try {
      const answer = await this.getUIContext().getPromptAction().showDialog({
        title: '覆盖本机备忘录？',
        message: '下载后，云端备忘录将替换本机现有的备忘录。',
        buttons: [
          { text: '取消', color: '#4D5D71' },
          { text: '覆盖并下载', color: '#2457CB' }
        ]
      });
      return answer.index === 1;
    } catch {
      return false;
    }
  }

  private async download(): Promise<void> {
    this.getUIContext().getFocusController().clearFocus();
    this.working = true;
    const result = await cloudSync.connect(this.enteredCode.trim(), () => this.confirmOverwrite());
    if (result === SyncResult.Downloaded) {
      this.enteredCode = '';
      this.enteringCode = false;
    }
    this.working = false;
    showToast(this.getUIContext(), syncMessage(result));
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
      Text('同步码').fontSize(22).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))

      if (this.syncCode) {
        Text(this.syncCode)
          .fontSize(15).fontColor($r('app.color.ink')).wordBreak(WordBreak.BREAK_ALL)
          .copyOption(CopyOptions.LocalDevice).padding(12).width('100%')
          .backgroundColor($r('app.color.card')).borderRadius(10)
        Button('复制同步码')
          .width('100%').height(44).backgroundColor($r('app.color.blue'))
          .onClick(() => { this.copyCode(); })
      } else if (this.enteringCode) {
        TextInput({ placeholder: '粘贴已有同步码', text: this.enteredCode })
          .width('100%').height(48).fontSize(15).backgroundColor($r('app.color.card'))
          .enabled(!this.working).onChange((value: string) => { this.enteredCode = value; })
        Button(this.working ? '正在读取' : '下载备忘录')
          .width('100%').height(44).backgroundColor($r('app.color.blue'))
          .enabled(!this.working).onClick(() => { this.download(); })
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
        .enabled(!this.working).onClick(() => { this.controller?.close(); })
    }.alignItems(HorizontalAlign.Start).padding(22)
  }
}
