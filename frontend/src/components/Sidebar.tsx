import React, { useState, useEffect } from 'react'
import { Layout, Select, Menu, Badge, Spin, Button, Modal, Input, Space, message, Popconfirm } from 'antd'
import { useNavigate, useLocation } from 'react-router-dom'
import {
  BookOutlined,
  UnorderedListOutlined,
  MenuFoldOutlined,
  MenuUnfoldOutlined,
  DatabaseOutlined,
  ReadOutlined,
  PlusOutlined,
  EditOutlined,
  DeleteOutlined,
} from '@ant-design/icons'
import {
  getSubjects,
  getSubjectQuestionTypes,
  createQuestionType,
  updateQuestionType,
  deleteQuestionType,
} from '../api/questions'
import { Subject, QuestionType } from '../types'
import UserSwitcher from './UserSwitcher'
import { useAuth } from '../contexts/AuthContext'
import { useQuestionFilter } from '../contexts/QuestionFilterContext'
import { appSider, brandLogo, brandSub, brandTitle } from '../styles/ui'

const { Sider } = Layout
const { Option } = Select

interface SidebarProps {
  selectedSubject: number | null
  selectedQuestionType: number | null
  onSubjectChange: (subjectId: number) => void
  onQuestionTypeChange: (typeId: number) => void
  collapsed: boolean
  onCollapse: (collapsed: boolean) => void
}

const Sidebar: React.FC<SidebarProps> = ({
  selectedSubject,
  selectedQuestionType,
  onSubjectChange,
  onQuestionTypeChange,
  collapsed,
  onCollapse,
}) => {
  const navigate = useNavigate()
  const location = useLocation()
  const [subjects, setSubjects] = useState<Subject[]>([])
  const [questionTypes, setQuestionTypes] = useState<QuestionType[]>([])
  const [loading, setLoading] = useState(false)
  const [modalOpen, setModalOpen] = useState(false)
  const [editingType, setEditingType] = useState<QuestionType | null>(null)
  const [typeName, setTypeName] = useState('')
  const [typeDesc, setTypeDesc] = useState('')
  const [saving, setSaving] = useState(false)
  const { user, sessionKey } = useAuth()
  const { typeCountVersion, refreshTypeCounts } = useQuestionFilter()

  const navKey = location.pathname.startsWith('/review') ? 'review' : 'bank'

  useEffect(() => {
    const loadSubjects = async () => {
      try {
        const res = await getSubjects()
        if (res.code === 200 && res.data?.subjects) {
          setSubjects(res.data.subjects)
          if (res.data.subjects.length > 0 && !selectedSubject) {
            onSubjectChange(res.data.subjects[0].id)
          }
        }
      } catch (err) {
        console.error('加载科目失败', err)
      }
    }
    loadSubjects()
  }, [])

  useEffect(() => {
    if (!selectedSubject) return
    const loadTypes = async () => {
      setLoading(true)
      setQuestionTypes([])
      try {
        const res = await getSubjectQuestionTypes(selectedSubject)
        if (res.code === 200 && res.data?.question_types) {
          setQuestionTypes(res.data.question_types)
        }
      } catch (err) {
        console.error('加载题型失败', err)
      } finally {
        setLoading(false)
      }
    }
    loadTypes()
  }, [selectedSubject, user?.id, user?.role, sessionKey, typeCountVersion])

  const handleSubjectChange = (value: number) => {
    onSubjectChange(value)
    onQuestionTypeChange(0)
  }

  const openCreateModal = () => {
    if (!selectedSubject) {
      message.warning('请先选择科目')
      return
    }
    setEditingType(null)
    setTypeName('')
    setTypeDesc('')
    setModalOpen(true)
  }

  const openEditModal = (qt: QuestionType, e: React.MouseEvent) => {
    e.stopPropagation()
    setEditingType(qt)
    setTypeName(qt.name)
    setTypeDesc(qt.description || '')
    setModalOpen(true)
  }

  const handleSaveType = async () => {
    if (!selectedSubject) return
    const name = typeName.trim()
    if (!name) {
      message.warning('请输入题型名称')
      return
    }
    setSaving(true)
    try {
      if (editingType) {
        const res = await updateQuestionType(editingType.id, {
          name,
          description: typeDesc.trim() || undefined,
        })
        if (res.code === 200) {
          message.success('题型已更新')
          setModalOpen(false)
          refreshTypeCounts()
        } else {
          message.error(res.message || '更新失败')
        }
      } else {
        const res = await createQuestionType(selectedSubject, {
          name,
          description: typeDesc.trim() || undefined,
        })
        if (res.code === 200) {
          message.success('题型已创建')
          setModalOpen(false)
          const newId = res.data?.question_type?.id
          refreshTypeCounts()
          if (newId) onQuestionTypeChange(newId)
        } else {
          message.error(res.message || '创建失败')
        }
      }
    } catch (err) {
      console.error(err)
    } finally {
      setSaving(false)
    }
  }

  const handleDeleteType = async (qt: QuestionType) => {
    try {
      const res = await deleteQuestionType(qt.id)
      if (res.code === 200) {
        message.success('题型已删除')
        if (selectedQuestionType === qt.id) onQuestionTypeChange(0)
        refreshTypeCounts()
      } else {
        message.error(res.message || '删除失败')
      }
    } catch (err) {
      console.error(err)
    }
  }

  const typeMenuItems = [
    {
      key: '0',
      icon: <UnorderedListOutlined />,
      label: <span>全部题型</span>,
    },
    ...questionTypes.map((qt) => ({
      key: qt.id.toString(),
      icon: <UnorderedListOutlined />,
      label: (
        <div className="flex items-center justify-between w-full gap-1">
          <span className="truncate flex-1">
            {qt.name}
            {qt.is_custom ? (
              <span className="ml-1 text-[10px] text-orange-500">自定义</span>
            ) : null}
          </span>
          <Badge
            count={qt.question_count || 0}
            size="small"
            className="ml-1 shrink-0"
            title={user?.role === 'admin' ? '公共错题数量' : '我的错题 + 公共错题（去重）'}
          />
          {qt.is_custom ? (
            <Space size={0} className="shrink-0" onClick={(e) => e.stopPropagation()}>
              <Button
                type="text"
                size="small"
                icon={<EditOutlined />}
                onClick={(e) => openEditModal(qt, e)}
              />
              <Popconfirm
                title="删除该自定义题型？"
                description="若仍有题目引用将无法删除"
                onConfirm={() => handleDeleteType(qt)}
                okText="删除"
                cancelText="取消"
              >
                <Button type="text" size="small" danger icon={<DeleteOutlined />} />
              </Popconfirm>
            </Space>
          ) : null}
        </div>
      ),
    })),
  ]

  const navItems = [
    {
      key: 'bank',
      icon: <DatabaseOutlined />,
      label: '错题库',
    },
    {
      key: 'review',
      icon: <ReadOutlined />,
      label: '错题复习',
    },
  ]

  const selectedTypeKeys =
    selectedQuestionType === null || selectedQuestionType === 0
      ? ['0']
      : [selectedQuestionType.toString()]

  return (
    <Sider
      trigger={null}
      collapsible
      collapsed={collapsed}
      width={280}
      className={appSider}
    >
      {/* 品牌区 */}
      <div className="px-4 pt-5 pb-4">
        {!collapsed ? (
          <div className="flex items-center gap-3 px-1">
            <div className={brandLogo}>
              <BookOutlined />
            </div>
            <div className="min-w-0">
              <div className={brandTitle}>错题管理系统</div>
              <div className={brandSub}>Error Notebook</div>
            </div>
          </div>
        ) : (
          <div className="flex justify-center">
            <div className={brandLogo}>
              <BookOutlined />
            </div>
          </div>
        )}
      </div>

      <UserSwitcher collapsed={collapsed} />

      {!collapsed && (
        <div className="px-4 pb-1">
          <div className="px-1 pb-1.5 text-[11px] font-semibold tracking-wider text-slate-400 uppercase">
            当前科目
          </div>
          <Select
            value={selectedSubject || undefined}
            onChange={handleSubjectChange}
            className="w-full"
            size="large"
            placeholder="选择科目"
          >
            {subjects.map((s) => (
              <Option key={s.id} value={s.id}>
                {s.icon} {s.name}
              </Option>
            ))}
          </Select>
        </div>
      )}

      {!collapsed && (
        <>
          <div className="px-5 pt-4 pb-1 text-[11px] font-semibold tracking-wider text-slate-400 uppercase">
            功能导航
          </div>
          <Menu
            mode="inline"
            selectedKeys={[navKey]}
            onClick={({ key }) => navigate(key === 'review' ? '/review' : '/')}
            items={navItems}
            className="border-0"
          />
        </>
      )}

      {!collapsed && (
        <div className="flex items-center justify-between pl-5 pr-3 pt-4 pb-1">
          <span className="text-[11px] font-semibold tracking-wider text-slate-400 uppercase">
            题型筛选
          </span>
          <Button
            type="link"
            size="small"
            icon={<PlusOutlined />}
            onClick={openCreateModal}
            className="px-0"
          >
            新增
          </Button>
        </div>
      )}

      <div className="pb-2">
        {!collapsed &&
          (loading ? (
            <div className="flex justify-center py-8">
              <Spin size="small" />
            </div>
          ) : (
            <Menu
              mode="inline"
              selectedKeys={selectedTypeKeys}
              onClick={({ key }) => onQuestionTypeChange(parseInt(key, 10))}
              items={typeMenuItems}
              className="border-0"
            />
          ))}
      </div>

      <div className="mt-auto flex justify-end border-t border-slate-100 px-4 py-3">
        {React.createElement(collapsed ? MenuUnfoldOutlined : MenuFoldOutlined, {
          className:
            'trigger text-base text-slate-400 cursor-pointer transition-colors hover:text-indigo-500',
          onClick: () => onCollapse(!collapsed),
        })}
      </div>

      <Modal
        title={editingType ? '重命名题型' : '新增自定义题型'}
        open={modalOpen}
        onOk={handleSaveType}
        onCancel={() => setModalOpen(false)}
        confirmLoading={saving}
        okText={editingType ? '保存' : '创建'}
        destroyOnClose
      >
        <div className="space-y-3 pt-2">
          <div>
            <div className="mb-1 text-sm text-gray-500">名称</div>
            <Input
              value={typeName}
              onChange={(e) => setTypeName(e.target.value)}
              placeholder="例如：圆锥曲线"
              maxLength={50}
            />
          </div>
          <div>
            <div className="mb-1 text-sm text-gray-500">描述（可选）</div>
            <Input.TextArea
              value={typeDesc}
              onChange={(e) => setTypeDesc(e.target.value)}
              placeholder="简要说明"
              rows={2}
            />
          </div>
          <div className="text-xs text-gray-400">自定义题型仅本人可见，基础题型不可改删。</div>
        </div>
      </Modal>
    </Sider>
  )
}

export default Sidebar
