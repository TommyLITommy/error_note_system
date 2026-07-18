import React from 'react'
import { Card, Tag, Button, Space, Tooltip, Popconfirm } from 'antd'
import {
  DeleteOutlined,
  ShareAltOutlined,
  CopyOutlined,
  BookOutlined,
  FireOutlined,
  FileTextOutlined,
} from '@ant-design/icons'
import { PublicWrongBank, UserPrivateWrong } from '../types'
import HtmlContent from './HtmlContent'

interface WrongQuestionCardProps {
  item: PublicWrongBank | UserPrivateWrong
  type: 'private' | 'public'
  /** 当前列表中的展示序号（从 1 开始，已含分页偏移） */
  displayIndex: number
  /** 是否显示删除按钮（个人错题：管理员或本人；公共错题：仅管理员） */
  showDelete?: boolean
  onDeletePrivate?: (wrongId: number) => void
  /** 仅管理员传入；访客不得设置此项 */
  onDeletePublic?: (wrongId: number) => void
  onContribute?: (questionId: number) => void
  onCollect?: (questionId: number) => void
  onViewDetail?: (item: PublicWrongBank | UserPrivateWrong, displayIndex: number) => void
}

const WrongQuestionCard: React.FC<WrongQuestionCardProps> = ({
  item,
  type,
  displayIndex,
  showDelete = false,
  onDeletePrivate,
  onDeletePublic,
  onContribute,
  onCollect,
  onViewDetail,
}) => {
  const isPrivate = type === 'private'
  const privateItem = isPrivate ? (item as UserPrivateWrong) : null
  const publicItem = !isPrivate ? (item as PublicWrongBank) : null

  const difficultyColors = ['', 'green', 'cyan', 'blue', 'orange', 'red']
  const difficultyLabels = ['', '简单', '较易', '中等', '较难', '困难']

  return (
    <Card
      className={`question-card mb-4 transition-all duration-200 ${
        isPrivate ? 'question-card--private' : 'question-card--public'
      }`}
      title={
        <div className="flex items-center justify-between">
          <div className="flex items-center gap-2">
            <Tooltip title={`题库题目 ID：${item.question_id}`}>
              <span className="text-slate-700 text-sm font-semibold tabular-nums">
                第 {displayIndex} 题
              </span>
            </Tooltip>
            <Tag color={difficultyColors[item.difficulty] || 'default'}>
              {difficultyLabels[item.difficulty] || '未知'}
            </Tag>
            {item.subject_name && (
              <Tag color="purple">{item.subject_name}</Tag>
            )}
            {item.question_type_name && (
              <Tag color="geekblue">{item.question_type_name}</Tag>
            )}
          </div>
          <Space>
            {isPrivate && privateItem && (
              <Tooltip title={`做错 ${privateItem.wrong_count} 次`}>
                <Tag icon={<FireOutlined />} color="error">
                  {privateItem.wrong_count} 次
                </Tag>
              </Tooltip>
            )}
            {!isPrivate && publicItem && (
              <Tooltip title={`全网做错 ${publicItem.total_wrong_count} 次`}>
                <Tag icon={<FireOutlined />} color="error">
                  {publicItem.total_wrong_count} 次
                </Tag>
              </Tooltip>
            )}
          </Space>
        </div>
      }
      actions={[
        <Tooltip title="查看详情">
          <Button
            type="text"
            icon={<FileTextOutlined />}
            onClick={() => onViewDetail?.(item, displayIndex)}
          >
            详情
          </Button>
        </Tooltip>,
        isPrivate && onContribute && (
          <Tooltip title="贡献到公共库">
            <Button
              type="text"
              icon={<ShareAltOutlined />}
              onClick={() => onContribute?.(item.question_id)}
            >
              贡献
            </Button>
          </Tooltip>
        ),
        !isPrivate && onCollect && (
          <Tooltip title="划归到个人库">
            <Button
              type="text"
              icon={<CopyOutlined />}
              onClick={() => onCollect?.(item.question_id)}
            >
              划归
            </Button>
          </Tooltip>
        ),
        isPrivate && showDelete && onDeletePrivate && (
          <Popconfirm
            title="确认删除"
            description="删除后仅移除个人错题，不影响公共库"
            onConfirm={() => onDeletePrivate(item.id)}
            okText="确认"
            cancelText="取消"
          >
            <Button type="text" danger icon={<DeleteOutlined />}>
              删除
            </Button>
          </Popconfirm>
        ),
        !isPrivate && showDelete && onDeletePublic && (
          <Popconfirm
            title="确认删除"
            description="删除后仅从公共错题库移除，个人错题库和题库题目不受影响"
            onConfirm={() => onDeletePublic(item.id)}
            okText="确认"
            cancelText="取消"
          >
            <Button type="text" danger icon={<DeleteOutlined />}>
              删除
            </Button>
          </Popconfirm>
        ),
      ].filter(Boolean)}
    >
      <div className="text-gray-800 text-base mb-3">
        <HtmlContent content={item.title} />
      </div>

      {isPrivate && privateItem?.personal_note && (
        <div className="mb-3 rounded-xl border-l-4 border-amber-400 bg-gradient-to-r from-amber-50 to-yellow-50/50 p-3">
          <div className="text-xs text-amber-600 mb-1 font-bold">个人笔记</div>
          <div className="text-sm text-gray-700">{privateItem.personal_note}</div>
        </div>
      )}

      <div className="flex items-center gap-2 text-xs text-gray-400">
        <BookOutlined />
        {isPrivate && privateItem ? (
          <span>来源：{privateItem.source}</span>
        ) : (
          <span>被收藏 {publicItem?.total_collect_count || 0} 次</span>
        )}
      </div>
    </Card>
  )
}

export default WrongQuestionCard
