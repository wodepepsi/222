import common from '@ohos.app.ability.common';
import fileIo from '@ohos.file.fs';
import picker from '@ohos.file.picker';
import nativeCodec from 'libquestionbankcodec.so';
import { util } from '@kit.ArkTS';
import { Question } from '../model/Question';
import { QuestionBankService, QuestionImportResult } from './QuestionBankService';

const COMPRESSED_CODEC_NAME: string = 'native-huffman-v1';
const COMPRESSED_FILE_SUFFIX: string = '.qpack.json';
const COMPRESSED_DIR_NAME: string = 'compressed-question-bank';
const COMPRESSED_FILE_NAME: string = `latest${COMPRESSED_FILE_SUFFIX}`;
const DEFAULT_EXPORT_FILE_NAME: string = `question-bank${COMPRESSED_FILE_SUFFIX}`;

interface NativeCompressionResult {
  payload: string;
  originalByteLength: number;
  compressedByteLength: number;
}

interface NativeQuestionBankCodecModule {
  compressText(text: string): NativeCompressionResult;
  decompressText(payload: string): string;
}

interface CompressedQuestionBankPackage {
  codec: string;
  exportedAt: string;
  questionCount: number;
  originalByteLength: number;
  compressedByteLength: number;
  payload: string;
}

export interface CompressedQuestionBankExportResult {
  savedPath: string;
  questionCount: number;
  originalByteLength: number;
  compressedByteLength: number;
}

export interface CompressedQuestionBankImportResult {
  filePath: string;
  questionCount: number;
  originalByteLength: number;
  compressedByteLength: number;
  importResult: QuestionImportResult;
}

function describeError(err: Object): string {
  try {
    return JSON.stringify(err);
  } catch (_) {
    return `${err}`;
  }
}

function buildCompressedPackage(questions: Question[]): CompressedQuestionBankPackage {
  const codec = nativeCodec as NativeQuestionBankCodecModule;
  const rawJsonText = JSON.stringify(questions);
  const compressionResult = codec.compressText(rawJsonText);
  return {
    codec: COMPRESSED_CODEC_NAME,
    exportedAt: new Date().toISOString(),
    questionCount: questions.length,
    originalByteLength: compressionResult.originalByteLength,
    compressedByteLength: compressionResult.compressedByteLength,
    payload: compressionResult.payload
  };
}

function parseCompressedPackage(textContent: string): CompressedQuestionBankPackage {
  let parsed: Object;
  try {
    parsed = JSON.parse(textContent) as Object;
  } catch (err) {
    throw new Error(`压缩题库文件不是合法 JSON：${describeError(err as Object)}`);
  }

  const compressedPackage = parsed as CompressedQuestionBankPackage;
  if (compressedPackage.codec !== COMPRESSED_CODEC_NAME) {
    throw new Error('压缩题库文件的 codec 不受支持');
  }
  if (typeof compressedPackage.payload !== 'string' || compressedPackage.payload.length === 0) {
    throw new Error('压缩题库文件缺少 payload');
  }
  return compressedPackage;
}

export class CompressedQuestionBankService {
  private static appContext: common.UIAbilityContext | null = null;

  static init(context: common.UIAbilityContext): void {
    CompressedQuestionBankService.appContext = context;
  }

  private static getAppContext(): common.UIAbilityContext {
    if (CompressedQuestionBankService.appContext === null) {
      throw new Error('应用上下文未初始化');
    }
    return CompressedQuestionBankService.appContext;
  }

  private static getDocumentPicker(): picker.DocumentViewPicker {
    return new picker.DocumentViewPicker(CompressedQuestionBankService.getAppContext());
  }

  private static getCompressedDirPath(): string {
    return `${CompressedQuestionBankService.getAppContext().filesDir}/${COMPRESSED_DIR_NAME}`;
  }

  static getLatestCompressedFilePath(): string {
    return `${CompressedQuestionBankService.getCompressedDirPath()}/${COMPRESSED_FILE_NAME}`;
  }

  private static ensureCompressedDir(): void {
    const targetDir = CompressedQuestionBankService.getCompressedDirPath();
    try {
      if (!fileIo.accessSync(targetDir)) {
        fileIo.mkdirSync(targetDir, true);
      }
    } catch (err) {
      throw new Error(`创建压缩题库目录失败：${targetDir}；${describeError(err as Object)}`);
    }
  }

  private static writeTextToFile(targetPathOrUri: string, textContent: string): void {
    try {
      const file = fileIo.openSync(targetPathOrUri, fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC);
      try {
        fileIo.writeSync(file.fd, textContent);
        fileIo.fsyncSync(file.fd);
      } finally {
        fileIo.closeSync(file);
      }
    } catch (err) {
      throw new Error(`写入文件失败：${targetPathOrUri}；${describeError(err as Object)}`);
    }
  }

  private static readTextFromFile(sourcePathOrUri: string): string {
    try {
      const file = fileIo.openSync(sourcePathOrUri, fileIo.OpenMode.READ_ONLY);
      try {
        const fileStat = fileIo.statSync(file.fd);
        const buffer = new ArrayBuffer(fileStat.size);
        const bytesRead = fileIo.readSync(file.fd, buffer);
        const textDecoder = util.TextDecoder.create('utf-8', { ignoreBOM: true });
        return textDecoder.decodeToString(new Uint8Array(buffer, 0, bytesRead));
      } finally {
        fileIo.closeSync(file);
      }
    } catch (err) {
      throw new Error(`读取文件失败：${sourcePathOrUri}；${describeError(err as Object)}`);
    }
  }

  static async pickCompressedFileUri(): Promise<string> {
    try {
      const options = new picker.DocumentSelectOptions();
      options.maxSelectNumber = 1;
      options.fileSuffixFilters = ['压缩题库文件|.qpack.json', 'JSON 文件|.json'];
      const uris = await CompressedQuestionBankService.getDocumentPicker().select(options);
      if (uris.length === 0) {
        throw new Error('未选择压缩题库文件');
      }
      return uris[0];
    } catch (err) {
      throw new Error(`选择压缩题库文件失败：${describeError(err as Object)}`);
    }
  }

  private static async requestSaveCompressedFileUri(): Promise<string> {
    try {
      const options = new picker.DocumentSaveOptions();
      options.newFileNames = [DEFAULT_EXPORT_FILE_NAME];
      const uris = await CompressedQuestionBankService.getDocumentPicker().save(options);
      if (uris.length === 0) {
        throw new Error('未选择压缩题库文件保存位置');
      }
      return uris[0];
    } catch (err) {
      throw new Error(`选择压缩题库文件保存位置失败：${describeError(err as Object)}`);
    }
  }

  static async exportCurrentQuestionBank(): Promise<CompressedQuestionBankExportResult> {
    const questions = QuestionBankService.getQuestions();
    if (questions.length === 0) {
      throw new Error('当前没有题库内容可导出');
    }

    const compressedPackage = buildCompressedPackage(questions);
    const packageText = JSON.stringify(compressedPackage, null, 2);
    const latestFilePath = CompressedQuestionBankService.getLatestCompressedFilePath();

    CompressedQuestionBankService.ensureCompressedDir();
    CompressedQuestionBankService.writeTextToFile(latestFilePath, packageText);

    const savedUri = await CompressedQuestionBankService.requestSaveCompressedFileUri();
    CompressedQuestionBankService.writeTextToFile(savedUri, packageText);

    return {
      savedPath: savedUri,
      questionCount: questions.length,
      originalByteLength: compressedPackage.originalByteLength,
      compressedByteLength: compressedPackage.compressedByteLength
    };
  }

  static async importQuestionsFromCompressedFileUri(fileUri: string): Promise<CompressedQuestionBankImportResult> {
    const textContent = CompressedQuestionBankService.readTextFromFile(fileUri);
    const compressedPackage = parseCompressedPackage(textContent);
    const codec = nativeCodec as NativeQuestionBankCodecModule;

    let rawJsonText = '';
    try {
      rawJsonText = codec.decompressText(compressedPackage.payload);
    } catch (err) {
      throw new Error(`原生解压失败：${describeError(err as Object)}`);
    }

    CompressedQuestionBankService.ensureCompressedDir();
    CompressedQuestionBankService.writeTextToFile(CompressedQuestionBankService.getLatestCompressedFilePath(), textContent);

    const importResult = await QuestionBankService.importQuestionsFromJsonText(rawJsonText);
    return {
      filePath: fileUri,
      questionCount: compressedPackage.questionCount,
      originalByteLength: compressedPackage.originalByteLength,
      compressedByteLength: compressedPackage.compressedByteLength,
      importResult
    };
  }

  static async importLatestCompressedQuestionBank(): Promise<CompressedQuestionBankImportResult> {
    const filePath = CompressedQuestionBankService.getLatestCompressedFilePath();
    const textContent = CompressedQuestionBankService.readTextFromFile(filePath);
    const compressedPackage = parseCompressedPackage(textContent);
    const codec = nativeCodec as NativeQuestionBankCodecModule;

    let rawJsonText = '';
    try {
      rawJsonText = codec.decompressText(compressedPackage.payload);
    } catch (err) {
      throw new Error(`原生解压失败：${describeError(err as Object)}`);
    }

    const importResult = await QuestionBankService.importQuestionsFromJsonText(rawJsonText);
    return {
      filePath,
      questionCount: compressedPackage.questionCount,
      originalByteLength: compressedPackage.originalByteLength,
      compressedByteLength: compressedPackage.compressedByteLength,
      importResult
    };
  }
}