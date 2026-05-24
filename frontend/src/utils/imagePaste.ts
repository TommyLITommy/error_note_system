const MAX_WIDTH = 960
const JPEG_QUALITY = 0.82
const MAX_BYTES = 800 * 1024

export async function fileToDataUrl(file: File): Promise<string> {
  const compressed = await compressImageFile(file)
  if (compressed.size > MAX_BYTES) {
    throw new Error('图片过大，请裁剪后重试（建议小于 800KB）')
  }
  return readFileAsDataUrl(compressed)
}

function readFileAsDataUrl(file: Blob): Promise<string> {
  return new Promise((resolve, reject) => {
    const reader = new FileReader()
    reader.onload = () => resolve(reader.result as string)
    reader.onerror = reject
    reader.readAsDataURL(file)
  })
}

export function compressImageFile(file: File): Promise<Blob> {
  return new Promise((resolve, reject) => {
    const img = new Image()
    const url = URL.createObjectURL(file)
    img.onload = () => {
      URL.revokeObjectURL(url)
      let { width, height } = img
      if (width > MAX_WIDTH) {
        height = Math.round((height * MAX_WIDTH) / width)
        width = MAX_WIDTH
      }
      const canvas = document.createElement('canvas')
      canvas.width = width
      canvas.height = height
      const ctx = canvas.getContext('2d')
      if (!ctx) {
        reject(new Error('无法处理图片'))
        return
      }
      ctx.drawImage(img, 0, 0, width, height)
      canvas.toBlob(
        (blob) => (blob ? resolve(blob) : reject(new Error('图片压缩失败'))),
        'image/jpeg',
        JPEG_QUALITY
      )
    }
    img.onerror = () => {
      URL.revokeObjectURL(url)
      reject(new Error('图片加载失败'))
    }
    img.src = url
  })
}

export function buildImageHtml(dataUrl: string): string {
  return `<p><img src="${dataUrl}" alt="粘贴图片" style="max-width:100%;height:auto;border-radius:6px;" /></p>`
}
