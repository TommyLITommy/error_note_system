import React from 'react'
import { Modal, Tag, Divider, Tooltip } from 'antd'
import { PublicWrongBank, UserPrivateWrong } from '../types'
import HtmlContent from './HtmlContent'

interface QuestionDetailModalProps {
  open: boolean
  item: PublicWrongBank | UserPrivateWrong | null
  /** 列表中的展示序号，可选 */
  displayIndex?: number
  onClose: () => void
}

const difficultyLabels = ['', '简单', '较易', '中等', '较难', '困难']

const QuestionDetailModal: React.FC<QuestionDetailModalProps> = ({
  open,
  item,
  displayIndex,
  onClose,
}) => {
  if (!item) return null

  const personalNote =
    'personal_note' in item ? (item as UserPrivateWrong).personal_note : null

  return (
    <Modal title="题目详情" open={open} onCancel={onClose} footer={null} width={720}>
      <div className="flex flex-wrap gap-2 mb-4">
        {displayIndex != null && <Tag>第 {displayIndex} 题</Tag>}
        <Tooltip title="题库中的题目主键，用于接口关联">
          <Tag color="default">ID {item.question_id}</Tag>
        </Tooltip>
        <Tag color="blue">{difficultyLabels[item.difficulty] || '未知'}</Tag>
        {item.subject_name && <Tag color="purple">{item.subject_name}</Tag>}
        {item.question_type_name && <Tag color="geekblue">{item.question_type_name}</Tag>}
      </div>

      <div className="mb-4">
        <div className="text-sm text-gray-500 mb-1">题目</div>
        <HtmlContent content={item.title} className="text-base" />
      </div>

      {item.answer && (
        <>
          <Divider className="my-3" />
          <div className="mb-4">
            <div className="text-sm text-gray-500 mb-1">答案</div>
            <HtmlContent content={item.answer} className="text-base text-green-700" />
          </div>
        </>
      )}

      {item.analysis && (
        <div className="mb-4">
          <div className="text-sm text-gray-500 mb-1">解析</div>
          <HtmlContent
            content={item.analysis}
            className="text-sm text-gray-700 bg-gray-50 p-3 rounded"
          />
        </div>
      )}

      {personalNote && (
        <div className="bg-yellow-50 p-3 rounded border-l-4 border-yellow-400">
          <div className="text-xs text-yellow-600 mb-1 font-bold">个人笔记</div>
          <div className="text-sm">{personalNote}</div>
        </div>
      )}
    </Modal>
  )
}

export default QuestionDetailModal
