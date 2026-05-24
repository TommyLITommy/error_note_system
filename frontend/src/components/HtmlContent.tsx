import React from 'react'
import { isHtmlContent } from '../utils/contentHtml'

interface HtmlContentProps {
  content: string
  className?: string
}

const HtmlContent: React.FC<HtmlContentProps> = ({ content, className = '' }) => {
  if (!content) return null

  if (isHtmlContent(content)) {
    return (
      <div
        className={`rich-content leading-relaxed ${className}`}
        dangerouslySetInnerHTML={{ __html: content }}
      />
    )
  }

  return <div className={`whitespace-pre-wrap leading-relaxed ${className}`}>{content}</div>
}

export default HtmlContent
