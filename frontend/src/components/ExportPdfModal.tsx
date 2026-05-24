import React, { useEffect, useState } from 'react'
import { Modal, Form, Select, InputNumber, Radio, Switch, Alert, message } from 'antd'
import { FilePdfOutlined } from '@ant-design/icons'
import { getSubjects, getSubjectQuestionTypes } from '../api/questions'
import { downloadWrongQuestionsPdf } from '../api/export'
import { useAuth } from '../contexts/AuthContext'
import { Subject, QuestionType } from '../types'

const { Option } = Select

/** 与侧边栏「全部题型」一致，0 表示混合题型 */
const MIXED_QUESTION_TYPE = 0

interface ExportPdfModalProps {
  open: boolean
  onClose: () => void
  defaultSubjectId?: number | null
  defaultQuestionTypeId?: number | null
}

type ExportSource = 'private' | 'public' | 'mixed'

const ExportPdfModal: React.FC<ExportPdfModalProps> = ({
  open,
  onClose,
  defaultSubjectId,
  defaultQuestionTypeId,
}) => {
  const [form] = Form.useForm()
  const { isAdmin } = useAuth()
  const [subjects, setSubjects] = useState<Subject[]>([])
  const [questionTypes, setQuestionTypes] = useState<QuestionType[]>([])
  const [loading, setLoading] = useState(false)
  const [selectedSubject, setSelectedSubject] = useState<number | null>(null)

  useEffect(() => {
    if (!open) return
    const load = async () => {
      const res = await getSubjects()
      if (res.code === 200 && res.data?.subjects) {
        setSubjects(res.data.subjects)
        const sid = defaultSubjectId || res.data.subjects[0]?.id
        if (sid) {
          form.setFieldsValue({
            subject_id: sid,
            source: isAdmin ? 'public' : 'private',
            question_type_id:
              defaultQuestionTypeId && defaultQuestionTypeId > 0
                ? defaultQuestionTypeId
                : MIXED_QUESTION_TYPE,
            count: 10,
            shuffle: false,
          })
          setSelectedSubject(sid)
        }
      }
    }
    load()
  }, [open, defaultSubjectId, defaultQuestionTypeId, form, isAdmin])

  useEffect(() => {
    if (!selectedSubject) {
      setQuestionTypes([])
      return
    }
    getSubjectQuestionTypes(selectedSubject).then((res) => {
      if (res.code === 200 && res.data?.question_types) {
        setQuestionTypes(res.data.question_types)
      }
    })
  }, [selectedSubject])

  const handleExport = async () => {
    try {
      const values = await form.validateFields()
      setLoading(true)
      await downloadWrongQuestionsPdf({
        subject_id: values.subject_id,
        source: values.source as ExportSource,
        question_type_id:
          values.question_type_id && values.question_type_id > 0
            ? values.question_type_id
            : null,
        count: values.count,
        shuffle: values.shuffle ?? false,
      })
      message.success('PDF 已开始下载')
      onClose()
    } catch (err) {
      console.error(err)
      const msg = err instanceof Error ? err.message : '导出失败，请稍后重试'
      message.error(msg)
    } finally {
      setLoading(false)
    }
  }

  return (
    <Modal
      title={
        <span>
          <FilePdfOutlined className="mr-2" />
          导出错题 PDF
        </span>
      }
      open={open}
      onCancel={onClose}
      onOk={handleExport}
      okText="导出并下载"
      confirmLoading={loading}
      width={520}
      destroyOnClose
    >
      <Alert
        type="info"
        showIcon
        className="mb-4"
        message="PDF 结构：前半部分为题目（无答案），后半部分统一附答案与解析。单次最多 50 题。"
      />

      <Form form={form} layout="vertical">
        <Form.Item
          name="subject_id"
          label="科目"
          rules={[{ required: true, message: '请选择科目' }]}
        >
          <Select
            placeholder="选择科目"
            onChange={(v) => {
              setSelectedSubject(v)
              form.setFieldValue('question_type_id', MIXED_QUESTION_TYPE)
            }}
          >
            {subjects.map((s) => (
              <Option key={s.id} value={s.id}>
                {s.icon} {s.name}
              </Option>
            ))}
          </Select>
        </Form.Item>

        <Form.Item name="source" label="错题来源" rules={[{ required: true }]}>
          {isAdmin ? (
            <Radio.Group>
              <Radio value="public">公共错题</Radio>
            </Radio.Group>
          ) : (
            <Radio.Group>
              <Radio value="private">个人错题</Radio>
              <Radio value="public">公共错题</Radio>
              <Radio value="mixed">混合（个人+公共去重）</Radio>
            </Radio.Group>
          )}
        </Form.Item>

        <Form.Item name="question_type_id" label="题型范围" initialValue={MIXED_QUESTION_TYPE}>
          <Select placeholder="选择题型范围">
            <Option value={MIXED_QUESTION_TYPE}>混合题型（不限单一类型）</Option>
            {questionTypes.map((qt) => (
              <Option key={qt.id} value={qt.id}>
                {qt.name}（约 {qt.question_count ?? 0} 题）
              </Option>
            ))}
          </Select>
        </Form.Item>

        <Form.Item
          name="count"
          label="导出题目数量"
          rules={[{ required: true }]}
          initialValue={10}
        >
          <InputNumber min={1} max={50} className="w-full" />
        </Form.Item>

        <Form.Item name="shuffle" label="随机抽题" valuePropName="checked">
          <Switch />
        </Form.Item>
      </Form>
    </Modal>
  )
}

export default ExportPdfModal
