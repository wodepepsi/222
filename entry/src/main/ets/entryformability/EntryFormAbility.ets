import common from '@ohos.app.ability.common';
import { formBindingData, FormExtensionAbility, formInfo, formProvider } from '@kit.FormKit';
import { Want } from '@kit.AbilityKit';
import { WidgetCardService } from '../services/WidgetCardService';

interface WidgetFormData {
  title: string;
  subtitle: string;
  questionCountLabel: string;
  questionCountValue: string;
  latestScoreLabel: string;
  latestScoreValue: string;
}

function buildFormData(): WidgetFormData {
  const snapshot = WidgetCardService.buildSnapshot();
  return {
    title: snapshot.title,
    subtitle: snapshot.subtitle,
    questionCountLabel: snapshot.questionCountLabel,
    questionCountValue: snapshot.questionCountValue,
    latestScoreLabel: snapshot.latestScoreLabel,
    latestScoreValue: snapshot.latestScoreValue
  };
}

export default class EntryFormAbility extends FormExtensionAbility {
  onAddForm(want: Want) {
    WidgetCardService.init(this.context as common.Context);
    return formBindingData.createFormBindingData(buildFormData());
  }

  onCastToNormalForm(formId: string) {
  }

  onUpdateForm(formId: string) {
    WidgetCardService.init(this.context as common.Context);
    formProvider.updateForm(formId, formBindingData.createFormBindingData(buildFormData())).catch((err: Object) => {
      console.error(`Failed to update form: ${JSON.stringify(err)}`);
    });
  }

  onChangeFormVisibility(newStatus: Record<string, number>) {
  }

  onFormEvent(formId: string, message: string) {
  }

  onRemoveForm(formId: string) {
  }

  onAcquireFormState(want: Want) {
    return formInfo.FormState.READY;
  }
}