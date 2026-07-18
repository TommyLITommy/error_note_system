import React, { useState, useEffect, useCallback, useRef } from 'react'
import {
  Empty,
  Spin,
  Tag,
  Button,
  Radio,
  Alert,
  Progress,
} from 'antd'
import {
  LeftOutlined,
  RightOutlined,
  EyeOutlined,
  EyeInvisibleOutlined,
  ClockCircleOutlined,
  FilePdfOutlined,
  ReadOutlined,
} from '@ant-design/icons'
import { getPrivateWrongList, getPublicWrongList } from '../api/questions'
import { useQuestionFilter } from '../contexts/QuestionFilterContext'
import { useAuth } from '../contexts/AuthContext'
import { useQuestionTimer } from '../hooks/useQuestionTimer'
import { PublicWrongBank, UserPrivateWrong } from '../types'
import HtmlContent from '../components/HtmlContent'
import ExportPdfModal from '../components/ExportPdfModal'
import {
  pageContainer,
  pageHeaderIcon,
  pageSubtitle,
  pageTitle,
  reviewPanel,
  reviewTimer,
} from '../styles/ui'

type ReviewSource = 'private' | 'public'
type ReviewItem = UserPrivateWrong | PublicWrongBank

const REVIEW_LIMIT = 500
const difficultyLabels = ['', '简单', '较易', '中等', '较难', '困难']

const ReviewSession: React.FC = () => {
  const { selectedSubject, selectedQuestionType } = useQuestionFilter()
  const { user, isAdmin, sessionKey } = useAuth()
  const [source, setSource] = useState<ReviewSource>('private')

  useEffect(() => {
    if (isAdmin) {
      setSource('public')
    }
  }, [isAdmin])
  const [questions, setQuestions] = useState<ReviewItem[]>([])
  const [loading, setLoading] = useState(false)
  const [currentIndex, setCurrentIndex] = useState(0)
  const [showAnswer, setShowAnswer] = useState(false)
  const [exportModalOpen, setExportModalOpen] = useState(false)
  const containerRef = useRef<HTMLDivElement>(null)

  const current = questions[currentIndex] ?? null
  const timerKey = current ? `${source}-${current.question_id}` : null
  const { formatted: timerText } = useQuestionTimer(timerKey)

  const loadQuestions = useCallback(async () => {
    if (!selectedSubject) return
    setLoading(true)
    try {
      const params: {
        subject_id: number
        question_type_id?: number
        skip: number
        limit: number
      } = {
        subject_id: selectedSubject,
        skip: 0,
        limit: REVIEW_LIMIT,
      }
      if (selectedQuestionType && selectedQuestionType > 0) {
        params.question_type_id = selectedQuestionType
      }

      if (source === 'private') {
        const res = await getPrivateWrongList(params)
        if (res.code === 200 && res.data?.private_wrongs) {
          setQuestions(res.data.private_wrongs)
        } else {
          setQuestions([])
        }
      } else {
        const res = await getPublicWrongList(params)
        if (res.code === 200 && res.data?.public_wrongs) {
          setQuestions(res.data.public_wrongs)
        } else {
          setQuestions([])
        }
      }
      setCurrentIndex(0)
      setShowAnswer(false)
    } catch (err) {
      console.error(err)
      setQuestions([])
    } finally {
      setLoading(false)
    }
  }, [selectedSubject, selectedQuestionType, source, user?.id, sessionKey])

  useEffect(() => {
    loadQuestions()
  }, [loadQuestions])

  const isFirst = currentIndex <= 0
  const isLast = questions.length === 0 || currentIndex >= questions.length - 1

  const goPrev = useCallback(() => {
    setCurrentIndex((i) => (i <= 0 ? i : i - 1))
  }, [])

  const goNext = useCallback(() => {
    setCurrentIndex((i) =>
      i >= questions.length - 1 ? i : i + 1
    )
  }, [questions.length])

  // 仅在实际换题时隐藏答案，避免在首尾题按方向键误触
  useEffect(() => {
    setShowAnswer(false)
  }, [currentIndex])

  const toggleAnswer = useCallback(() => {
    setShowAnswer((v) => !v)
  }, [])

  const focusReviewArea = useCallback(() => {
    containerRef.current?.focus()
  }, [])

  const handleSourceChange = (next: ReviewSource) => {
    setSource(next)
    requestAnimationFrame(() => focusReviewArea())
  }

  useEffect(() => {
    const onKeyDown = (e: KeyboardEvent) => {
      const target = e.target as HTMLElement
      if (
        target.tagName === 'INPUT' ||
        target.tagName === 'TEXTAREA' ||
        target.isContentEditable
      ) {
        return
      }

      if (e.code === 'Space') {
        e.preventDefault()
        toggleAnswer()
        return
      }

      // 捕获阶段拦截，避免 ← → 被顶部 Radio 抢走（公共/个人切换）
      if (e.key === 'ArrowLeft' || e.key === 'ArrowRight') {
        e.preventDefault()
        e.stopPropagation()
        if (e.key === 'ArrowLeft' && currentIndex > 0) {
          goPrev()
        } else if (e.key === 'ArrowRight' && currentIndex < questions.length - 1) {
          goNext()
        }
      }
    }

    window.addEventListener('keydown', onKeyDown, true)
    return () => window.removeEventListener('keydown', onKeyDown, true)
  }, [toggleAnswer, goPrev, goNext, currentIndex, questions.length])

  useEffect(() => {
    focusReviewArea()
  }, [currentIndex, focusReviewArea])

  const progressPercent =
    questions.length > 0 ? Math.round(((currentIndex + 1) / questions.length) * 100) : 0

  if (!selectedSubject) {
    return (
      <div className={pageContainer}>
        <Empty description="请先在左侧选择科目" className="py-20" />
      </div>
    )
  }

  return (
    <div
      ref={containerRef}
      tabIndex={-1}
      className={`${pageContainer} outline-none`}
    >
      <div className="flex flex-wrap items-center justify-between gap-4 mb-4">
        <div className="flex items-center gap-4">
          <div className={pageHeaderIcon}>
            <ReadOutlined />
          </div>
          <div>
            <h1 className={pageTitle}>错题复习</h1>
            <p className={pageSubtitle}>
              空格显示/隐藏答案 · ← → 切换题目 · 换题后计时自动归零
            </p>
          </div>
        </div>
        <div className="flex flex-wrap items-center gap-3">
          {!isAdmin ? (
            <Radio.Group
              value={source}
              onChange={(e) => handleSourceChange(e.target.value as ReviewSource)}
              optionType="button"
              buttonStyle="solid"
            >
              <Radio.Button value="private" onClick={focusReviewArea}>
                个人错题
              </Radio.Button>
              <Radio.Button value="public" onClick={focusReviewArea}>
                公共错题
              </Radio.Button>
            </Radio.Group>
          ) : (
            <Tag color="purple">公共错题复习</Tag>
          )}
          <Button onClick={loadQuestions}>刷新题目</Button>
          <Button icon={<FilePdfOutlined />} onClick={() => setExportModalOpen(true)}>
            导出 PDF
          </Button>
        </div>
      </div>

      <Alert
        type="info"
        showIcon
        className="mb-4"
        message={
          <span>
            当前筛选：科目 ID {selectedSubject}
            {selectedQuestionType && selectedQuestionType > 0
              ? ` · 题型 ID ${selectedQuestionType}`
              : ' · 全部题型'}
          </span>
        }
      />

      {loading ? (
        <div className="flex justify-center py-24">
          <Spin size="large" />
        </div>
      ) : questions.length === 0 ? (
        <Empty
          description="当前筛选下暂无错题，请切换科目/题型或先去错题库添加"
          className="py-20"
        />
      ) : (
        <>
          <div className="flex flex-wrap items-center justify-between gap-3 mb-4">
            <div className="flex items-center gap-3">
              <Tag color="blue">
                {currentIndex + 1} / {questions.length}
              </Tag>
              {current && (
                <>
                  <Tag color="purple">{current.subject_name}</Tag>
                  <Tag color="geekblue">{current.question_type_name}</Tag>
                  <Tag>{difficultyLabels[current.difficulty] || '未知'}</Tag>
                </>
              )}
            </div>
            <div className="flex items-center gap-4">
              <span className={reviewTimer}>
                <ClockCircleOutlined />
                {timerText}
              </span>
              <Button
                type={showAnswer ? 'default' : 'primary'}
                icon={showAnswer ? <EyeInvisibleOutlined /> : <EyeOutlined />}
                onClick={toggleAnswer}
              >
                {showAnswer ? '隐藏答案' : '显示答案'}
              </Button>
            </div>
          </div>

          <Progress percent={progressPercent} showInfo={false} className="mb-4" />

          <div className="grid grid-cols-1 lg:grid-cols-2 gap-4 min-h-[420px]">
            <section
              className={`${reviewPanel} border border-slate-200 bg-gradient-to-b from-indigo-50/60 to-white p-6 flex flex-col`}
            >
              <h2 className="text-sm font-semibold text-indigo-400 mb-3 uppercase tracking-wider">
                题目
              </h2>
              <div className="flex-1 text-lg text-gray-900">
                {current?.title && <HtmlContent content={current.title} />}
              </div>
              {'personal_note' in (current || {}) &&
                (current as UserPrivateWrong)?.personal_note && (
                  <div className="mt-4 rounded-xl border-l-4 border-amber-400 bg-gradient-to-r from-amber-50 to-yellow-50/50 p-3 text-sm">
                    <span className="font-semibold text-amber-700">笔记：</span>
                    {(current as UserPrivateWrong).personal_note}
                  </div>
                )}
            </section>

            <section
              className={`${reviewPanel} border p-6 flex flex-col ${
                showAnswer
                  ? 'border-emerald-300 bg-gradient-to-b from-emerald-50/80 to-white'
                  : 'border-dashed border-slate-300 bg-slate-50'
              }`}
            >
              <h2
                className={`text-sm font-semibold mb-3 uppercase tracking-wider ${
                  showAnswer ? 'text-emerald-500' : 'text-slate-400'
                }`}
              >
                答案与解析
              </h2>
              {showAnswer ? (
                <div className="flex-1 space-y-4">
                  <div>
                    <div className="text-xs text-gray-500 mb-1">答案</div>
                    {current?.answer ? (
                      <HtmlContent content={current.answer} className="text-base text-emerald-800" />
                    ) : (
                      <span className="text-gray-500">（暂无答案）</span>
                    )}
                  </div>
                  {current?.analysis && (
                    <div>
                      <div className="text-xs text-gray-500 mb-1">解析</div>
                      <HtmlContent content={current.analysis} className="text-sm text-gray-700" />
                    </div>
                  )}
                </div>
              ) : (
                <div className="flex-1 flex items-center justify-center text-gray-400">
                  按空格键或点击「显示答案」查看
                </div>
              )}
            </section>
          </div>

          <div className="flex justify-center items-center gap-4 mt-6">
            <Button
              size="large"
              icon={<LeftOutlined />}
              disabled={isFirst}
              onClick={goPrev}
            >
              上一题
            </Button>
            <Button
              size="large"
              type="primary"
              icon={<RightOutlined />}
              iconPosition="end"
              disabled={isLast}
              onClick={goNext}
            >
              下一题
            </Button>
          </div>
        </>
      )}
      <ExportPdfModal
        open={exportModalOpen}
        onClose={() => setExportModalOpen(false)}
        defaultSubjectId={selectedSubject}
        defaultQuestionTypeId={selectedQuestionType}
      />
    </div>
  )
}

export default ReviewSession
