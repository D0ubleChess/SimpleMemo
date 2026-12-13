import { UIAbility } from '@kit.AbilityKit';
import { KeyboardAvoidMode, window } from '@kit.ArkUI';
import { cloudSync, memoStorage } from '../utils/MemoStorage';

export default class EntryAbility extends UIAbility {
  onWindowStageCreate(windowStage: window.WindowStage): void {
    windowStage.loadContent('pages/Index', (error) => {
      if (error.code === 0) {
        this.configureWindow(windowStage);
        memoStorage.restore();
      }
    });
  }

  private async configureWindow(windowStage: window.WindowStage): Promise<void> {
    try {
      const mainWindow = windowStage.getMainWindowSync();
      mainWindow.getUIContext().setKeyboardAvoidMode(KeyboardAvoidMode.RESIZE);
      await mainWindow.setWindowLayoutFullScreen(false);
      await mainWindow.setWindowSystemBarProperties({
        statusBarColor: '#FFFFFF',
        statusBarContentColor: '#182334',
        navigationBarColor: '#FFFFFF',
        navigationBarContentColor: '#182334'
      });
    } catch {
      // 窗口配置失败时仍可使用默认布局和本地数据。
    }
  }

  onForeground(): void {
    cloudSync.onForeground();
  }
}
