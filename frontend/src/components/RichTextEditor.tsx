import React, { useRef, useEffect, useCallback } from 'react'
import { Upload, message } from 'antd'
import { PictureOutlined, UploadOutlined } from '@ant-design/icons'
import { buildImageHtml, fileToDataUrl } from '../utils/imagePaste'

interface RichTextEditorProps {
  value?: string
  onChange?: (html: string) => void
  placeholder?: string
  minHeight?: number
}

const RichTextEditor: React.FC<RichTextEditorProps> = ({
  value = '',
  onChange,
  placeholder = '输入文字，或直接粘贴 / 拖入图片',
  minHeight = 120,
}) => {
  const editorRef = useRef<HTMLDivElement>(null)
  const syncingRef = useRef(false)

  useEffect(() => {
    const el = editorRef.current
    if (!el || syncingRef.current) return
    if (el.innerHTML !== value) {
      el.innerHTML = value || ''
    }
  }, [value])

  const emitChange = useCallback(() => {
    const html = editorRef.current?.innerHTML ?? ''
    const normalized = html === '<br>' ? '' : html
    onChange?.(normalized)
  }, [onChange])

  const insertImageHtml = useCallback(
    async (file: File) => {
      try {
        const dataUrl = await fileToDataUrl(file)
        const imgHtml = buildImageHtml(dataUrl)
        editorRef.current?.focus()
        document.execCommand('insertHTML', false, imgHtml)
        emitChange()
      } catch (err) {
        message.error(err instanceof Error ? err.message : '图片插入失败')
      }
    },
    [emitChange]
  )

  const handlePaste = useCallback(
    async (e: React.ClipboardEvent) => {
      const items = e.clipboardData?.items
      if (!items) return

      const imageItem = Array.from(items).find((item) => item.type.startsWith('image/'))
      if (!imageItem) return

      e.preventDefault()
      const file = imageItem.getAsFile()
      if (file) await insertImageHtml(file)
    },
    [insertImageHtml]
  )

  const handleDrop = useCallback(
    async (e: React.DragEvent) => {
      const file = Array.from(e.dataTransfer.files).find((f) => f.type.startsWith('image/'))
      if (!file) return
      e.preventDefault()
      await insertImageHtml(file)
    },
    [insertImageHtml]
  )

  return (
    <div className="rich-editor border border-gray-200 rounded-lg overflow-hidden bg-white">
      <div className="flex items-center gap-2 px-2 py-1.5 bg-gray-50 border-b border-gray-200 text-xs text-gray-500">
        <PictureOutlined />
        <span>支持 Ctrl+V 粘贴截图、拖入图片</span>
        <Upload
          showUploadList={false}
          accept="image/*"
          beforeUpload={(file) => {
            insertImageHtml(file)
            return false
          }}
        >
          <span className="ml-auto text-blue-600 cursor-pointer hover:text-blue-700 flex items-center gap-1">
            <UploadOutlined /> 上传图片
          </span>
        </Upload>
      </div>
      <div
        ref={editorRef}
        contentEditable
        role="textbox"
        aria-multiline
        className="px-3 py-2 outline-none text-base text-gray-800"
        style={{ minHeight }}
        data-placeholder={placeholder}
        onInput={emitChange}
        onBlur={emitChange}
        onPaste={handlePaste}
        onDrop={handleDrop}
        onDragOver={(e) => e.preventDefault()}
        suppressContentEditableWarning
      />
    </div>
  )
}

export default RichTextEditor
