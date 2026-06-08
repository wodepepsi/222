export interface NativeCompressionResult {
  payload: string;
  originalByteLength: number;
  compressedByteLength: number;
}

export const compressText: (text: string) => NativeCompressionResult;
export const decompressText: (payload: string) => string;