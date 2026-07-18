import React, { useState, useEffect, useMemo } from 'react'
import {
  Modal,
  Form,
  Input,
  Select,
  Button,
  message,
  Tabs,
  Alert,
  Segmented,
  Table,
  Space,
  Card,
  Divider,
} from 'antd'
import {
  PlusOutlined,
  DeleteOutlined,
  FileTextOutlined,
  UnorderedListOutlined,
  ImportOutlined,
} from '@ant-design/icons'
import {
  addPrivateWrong,
  batchAddPrivateWrong,
  getSubjects,
  getSubjectQuestionTypes,
} from '../api/questions'
import { Subject, QuestionType } from '../types'
import RichTextEditor from './RichTextEditor'
import { plainTextPreview, parseBatchText, parseBatchJson, BatchQuestionDraft } from '../utils/contentHtml'
import { DIFFICULTY_OPTIONS } from '../constants/difficulty'

const { TextArea } = Input
const { Option } = Select

interface AddQuestionModalProps {
  visible: boolean
  onClose: () => void
  onSuccess: () => void
}

type MainTab = 'single' | 'batch'
type BatchMode = 'text' | 'form' | 'json'

const BATCH_TEXT_EXAMPLE = `第一题题干内容（可多行）
【答案】参考答案
【解析】可选解析
【笔记】可选个人笔记
---
第二题题干
【答案】第二题答案`

const BATCH_JSON_EXAMPLE = `[
  {
    "title": "题目一",
    "answer": "答案一",
    "analysis": "解析一"
  },
  {
    "title": "题目二",
    "answer": "答案二"
  }
]`

const hasContent = (html?: string) => {
  if (!html) return false
  if (/<img\s/i.test(html)) return true
  return html.replace(/<[^>]+>/g, '').trim().length > 0
}

const AddQuestionModal: React.FC<AddQuestionModalProps> = ({
  visible,
  onClose,
  onSuccess,
}) => {
  const [form] = Form.useForm()
  const [batchForm] = Form.useForm()
  const [subjects, setSubjects] = useState<Subject[]>([])
  const [questionTypes, setQuestionTypes] = useState<QuestionType[]>([])
  const [selectedSubject, setSelectedSubject] = useState<number | null>(null)
  const [loading, setLoading] = useState(false)
  const [mainTab, setMainTab] = useState<MainTab>('single')
  const [batchMode, setBatchMode] = useState<BatchMode>('text')
  const [batchText, setBatchText] = useState('')
  const [batchJson, setBatchJson] = useState('')
  const [titleHtml, setTitleHtml] = useState('')
  const [answerHtml, setAnswerHtml] = useState('')
  const [analysisHtml, setAnalysisHtml] = useState('')

  useEffect(() => {
    if (!visible) return
    const loadSubjects = async () => {
      try {
        const res = await getSubjects()
        if (res.code === 200 && res.data?.subjects) {
          setSubjects(res.data.subjects)
        }
      } catch (err) {
        console.error(err)
      }
    }
    loadSubjects()
    setMainTab('single')
    setBatchMode('text')
    setBatchText('')
    setBatchJson('')
    setTitleHtml('')
    setAnswerHtml('')
    setAnalysisHtml('')
    form.resetFields()
    batchForm.resetFields()
    batchForm.setFieldsValue({ items: [{ title: '' }] })
  }, [visible, form, batchForm])

  useEffect(() => {
    if (!selectedSubject) {
      setQuestionTypes([])
      return
    }
    const loadTypes = async () => {
      try {
        const res = await getSubjectQuestionTypes(selectedSubject)
        if (res.code === 200 && res.data?.question_types) {
          setQuestionTypes(res.data.question_types)
        }
      } catch (err) {
        console.error(err)
      }
    }
    loadTypes()
  }, [selectedSubject])

  const parsedFromText = useMemo(() => {
    if (!batchText.trim()) return [] as BatchQuestionDraft[]
    try {
      return parseBatchText(batchText)
    } catch {
      return []
    }
  }, [batchText])

  const parsedFromJson = useMemo(() => {
    if (!batchJson.trim()) return [] as BatchQuestionDraft[]
    try {
      return parseBatchJson(batchJson)
    } catch {
      return []
    }
  }, [batchJson])

  const resetAndClose = () => {
    form.resetFields()
    batchForm.resetFields()
    onClose()
  }

  const getSharedMeta = async () => {
    const values = await form.validateFields(['subject_id', 'question_type_id', 'difficulty'])
    return {
      subject_id: values.subject_id as number,
      question_type_id: values.question_type_id as number,
      difficulty: (values.difficulty as number) ?? 3,
    }
  }

  const handleSingleSubmit = async () => {
    if (!hasContent(titleHtml)) {
      message.warning('请填写题目内容')
      return
    }
    try {
      const meta = await getSharedMeta()
      const extra = await form.validateFields(['personal_note'])
      setLoading(true)
      const res = await addPrivateWrong({
        ...meta,
        title: titleHtml,
        answer: answerHtml || undefined,
        analysis: analysisHtml || undefined,
        personal_note: extra.personal_note,
      })
      if (res.code === 200) {
        message.success('个人错题添加成功')
        onSuccess()
        resetAndClose()
      }
    } catch (err) {
      console.error(err)
    } finally {
      setLoading(false)
    }
  }

  const submitBatchItems = async (items: BatchQuestionDraft[]) => {
    const valid = items.filter((i) => hasContent(i.title))
    if (valid.length === 0) {
      message.warning('没有可导入的有效题目')
      return
    }
    if (valid.length > 50) {
      message.warning('单次最多导入 50 道题')
      return
    }
    try {
      const meta = await getSharedMeta()
      setLoading(true)
      const res = await batchAddPrivateWrong({
        ...meta,
        items: valid.map((i) => ({
          title: i.title,
          answer: i.answer,
          analysis: i.analysis,
          personal_note: i.personal_note,
        })),
      })
      if (res.code === 200) {
        message.success(res.message || `成功导入 ${valid.length} 条`)
        onSuccess()
        resetAndClose()
      }
    } catch (err) {
      console.error(err)
    } finally {
      setLoading(false)
    }
  }

  const handleBatchTextSubmit = () => {
    try {
      const items = parseBatchText(batchText)
      if (items.length === 0) {
        message.warning('未能解析到题目，请检查格式')
        return
      }
      submitBatchItems(items)
    } catch (e) {
      message.error(e instanceof Error ? e.message : '解析失败')
    }
  }

  const handleBatchJsonSubmit = () => {
    try {
      const items = parseBatchJson(batchJson)
      submitBatchItems(items)
    } catch (e) {
      message.error(e instanceof Error ? e.message : 'JSON 格式错误')
    }
  }

  const handleBatchFormSubmit = async () => {
    try {
      const values = await batchForm.validateFields()
      const items = (values.items as BatchQuestionDraft[]).filter((i) => plainTextPreview(i.title))
      submitBatchItems(items)
    } catch {
      message.warning('请完善列表中的题目内容')
    }
  }

  const previewColumns = [
    {
      title: '#',
      width: 48,
      render: (_: unknown, __: unknown, index: number) => index + 1,
    },
    {
      title: '题目预览',
      dataIndex: 'title',
      render: (t: string) => plainTextPreview(t, 80),
    },
    {
      title: '答案',
      dataIndex: 'answer',
      width: 100,
      render: (t?: string) => (t ? plainTextPreview(t, 30) : '—'),
    },
  ]

  const sharedFilters = (
    <Card size="small" className="mb-4 bg-slate-50 border-slate-200">
      <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
        <Form.Item
          name="subject_id"
          label="科目"
          rules={[{ required: true, message: '请选择科目' }]}
          className="mb-0"
        >
          <Select placeholder="选择科目" onChange={(v) => setSelectedSubject(v)}>
            {subjects.map((s) => (
              <Option key={s.id} value={s.id}>
                {s.icon} {s.name}
              </Option>
            ))}
          </Select>
        </Form.Item>
        <Form.Item
          name="question_type_id"
          label="题型"
          rules={[{ required: true, message: '请选择题型' }]}
          className="mb-0"
        >
          <Select placeholder="选择题型">
            {questionTypes.map((qt) => (
              <Option key={qt.id} value={qt.id}>
                {qt.name}
              </Option>
            ))}
          </Select>
        </Form.Item>
        <Form.Item
          name="difficulty"
          label="难度"
          initialValue={3}
          rules={[{ required: true, message: '请选择难度' }]}
          className="mb-0"
        >
          <Select placeholder="选择难度" options={[...DIFFICULTY_OPTIONS]} />
        </Form.Item>
      </div>
    </Card>
  )

  const batchContent = (
    <div>
      <Alert
        type="info"
        showIcon
        className="mb-4"
        message="批量导入说明"
        description="上方科目、题型、难度将应用于本批全部题目。文本模式用 --- 分隔多题；JSON 模式支持粘贴数组。"
      />
      <Segmented
        block
        className="mb-4"
        value={batchMode}
        onChange={(v) => setBatchMode(v as BatchMode)}
        options={[
          { label: '文本分隔', value: 'text', icon: <FileTextOutlined /> },
          { label: '逐条填写', value: 'form', icon: <UnorderedListOutlined /> },
          { label: 'JSON 导入', value: 'json', icon: <ImportOutlined /> },
        ]}
      />

      {batchMode === 'text' && (
        <>
          <div className="grid grid-cols-1 lg:grid-cols-2 gap-4">
            <div>
              <div className="text-sm text-gray-600 mb-2">粘贴或输入（用 --- 分隔多题）</div>
              <TextArea
                rows={14}
                value={batchText}
                onChange={(e) => setBatchText(e.target.value)}
                placeholder={BATCH_TEXT_EXAMPLE}
                className="font-mono text-sm"
              />
              <Button
                type="link"
                size="small"
                className="px-0 mt-1"
                onClick={() => setBatchText(BATCH_TEXT_EXAMPLE)}
              >
                填入示例
              </Button>
            </div>
            <div>
              <div className="text-sm text-gray-600 mb-2">
                解析预览（{parsedFromText.length} 题）
              </div>
              <Table
                size="small"
                rowKey={(_, i) => String(i)}
                dataSource={parsedFromText}
                columns={previewColumns}
                pagination={false}
                scroll={{ y: 280 }}
                locale={{ emptyText: '输入内容后自动预览' }}
              />
            </div>
          </div>
          <Divider />
          <Button
            type="primary"
            icon={<ImportOutlined />}
            loading={loading}
            onClick={handleBatchTextSubmit}
            disabled={parsedFromText.length === 0}
          >
            导入 {parsedFromText.length || 0} 道题
          </Button>
        </>
      )}

      {batchMode === 'json' && (
        <>
          <TextArea
            rows={12}
            value={batchJson}
            onChange={(e) => setBatchJson(e.target.value)}
            placeholder={BATCH_JSON_EXAMPLE}
            className="font-mono text-sm mb-2"
          />
          <Button type="link" size="small" className="px-0 mb-3" onClick={() => setBatchJson(BATCH_JSON_EXAMPLE)}>
            填入示例
          </Button>
          {parsedFromJson.length > 0 && (
            <Table
              size="small"
              className="mb-4"
              rowKey={(_, i) => String(i)}
              dataSource={parsedFromJson}
              columns={previewColumns}
              pagination={false}
            />
          )}
          <Button
            type="primary"
            icon={<ImportOutlined />}
            loading={loading}
            onClick={handleBatchJsonSubmit}
            disabled={!batchJson.trim()}
          >
            导入 JSON
          </Button>
        </>
      )}

      {batchMode === 'form' && (
        <Form form={batchForm} layout="vertical">
          <Form.List name="items">
            {(fields, { add, remove }) => (
              <>
                {fields.map((field, index) => (
                  <Card
                    key={field.key}
                    size="small"
                    className="mb-3"
                    title={`第 ${index + 1} 题`}
                    extra={
                      fields.length > 1 ? (
                        <Button
                          type="text"
                          danger
                          size="small"
                          icon={<DeleteOutlined />}
                          onClick={() => remove(field.name)}
                        />
                      ) : null
                    }
                  >
                    <Form.Item
                      {...field}
                      name={[field.name, 'title']}
                      label="题目"
                      rules={[{ required: true, message: '请输入题目' }]}
                    >
                      <RichTextEditor minHeight={100} placeholder="题目内容，可粘贴图片" />
                    </Form.Item>
                    <div className="grid grid-cols-1 md:grid-cols-2 gap-3">
                      <Form.Item {...field} name={[field.name, 'answer']} label="答案">
                        <RichTextEditor minHeight={72} placeholder="可选" />
                      </Form.Item>
                      <Form.Item {...field} name={[field.name, 'analysis']} label="解析">
                        <RichTextEditor minHeight={72} placeholder="可选" />
                      </Form.Item>
                    </div>
                    <Form.Item {...field} name={[field.name, 'personal_note']} label="笔记">
                      <TextArea rows={2} placeholder="可选" />
                    </Form.Item>
                  </Card>
                ))}
                <Space className="w-full justify-between">
                  <Button type="dashed" icon={<PlusOutlined />} onClick={() => add({ title: '' })}>
                    添加一题
                  </Button>
                  <Button
                    type="primary"
                    icon={<ImportOutlined />}
                    loading={loading}
                    onClick={handleBatchFormSubmit}
                  >
                    导入 {fields.length} 道题
                  </Button>
                </Space>
              </>
            )}
          </Form.List>
        </Form>
      )}
    </div>
  )

  const singleContent = (
    <>
      <Form.Item label="题目" required>
        <RichTextEditor
          value={titleHtml}
          onChange={setTitleHtml}
          minHeight={140}
          placeholder="题目内容，支持粘贴截图"
        />
      </Form.Item>
      <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
        <Form.Item label="答案">
          <RichTextEditor
            value={answerHtml}
            onChange={setAnswerHtml}
            minHeight={100}
            placeholder="可选"
          />
        </Form.Item>
        <Form.Item label="解析">
          <RichTextEditor
            value={analysisHtml}
            onChange={setAnalysisHtml}
            minHeight={100}
            placeholder="可选"
          />
        </Form.Item>
      </div>
      <Form.Item name="personal_note" label="个人笔记">
        <TextArea rows={2} placeholder="记录你的个人笔记（可选）" />
      </Form.Item>
    </>
  )

  return (
    <Modal
      title="导入错题"
      open={visible}
      onCancel={resetAndClose}
      width={920}
      destroyOnClose
      footer={
        mainTab === 'single' ? (
          <Space>
            <Button onClick={resetAndClose}>取消</Button>
            <Button
              type="primary"
              icon={<PlusOutlined />}
              loading={loading}
              onClick={handleSingleSubmit}
            >
              保存错题
            </Button>
          </Space>
        ) : (
          <Button onClick={resetAndClose}>关闭</Button>
        )
      }
    >
      <Form form={form} layout="vertical" initialValues={{ difficulty: 3 }}>
        {sharedFilters}
        <Tabs
          activeKey={mainTab}
          onChange={(k) => setMainTab(k as MainTab)}
          items={[
            {
              key: 'single',
              label: '单题添加',
              children: singleContent,
            },
            {
              key: 'batch',
              label: '批量导入',
              children: batchContent,
            },
          ]}
        />
      </Form>
    </Modal>
  )
}

export default AddQuestionModal
