import React, { useState, useEffect, useCallback, useRef } from 'react'
import { Tabs, Button, Empty, Spin, message, Pagination, Alert, Badge } from 'antd'
import {
  GlobalOutlined,
  PlusOutlined,
  ReloadOutlined,
  BookOutlined,
  FilePdfOutlined,
  DatabaseOutlined,
  PlayCircleOutlined,
} from '@ant-design/icons'
import { Link } from 'react-router-dom'
import WrongQuestionCard from '../components/WrongQuestionCard'
import AddQuestionModal from '../components/AddQuestionModal'
import QuestionDetailModal from '../components/QuestionDetailModal'
import ExportPdfModal from '../components/ExportPdfModal'
import {
  getPublicWrongList,
  getPrivateWrongList,
  contributeToPublic,
  collectToPrivate,
  deletePrivateWrong,
  deletePublicWrong,
} from '../api/questions'
import { useQuestionFilter } from '../contexts/QuestionFilterContext'
import { useAuth } from '../contexts/AuthContext'
import { PublicWrongBank, UserPrivateWrong } from '../types'
import {
  pageContainer,
  pageHeaderIcon,
  pageSubtitle,
  pageTitle,
  questionListSurface,
} from '../styles/ui'

type TabKey = 'private' | 'public'

const TabCountBadge: React.FC<{ count: number }> = ({ count }) => (
  <Badge
    count={count}
    overflowCount={999}
    showZero
    style={{
      background: 'linear-gradient(135deg, #6366f1, #8b5cf6)',
      boxShadow: '0 2px 8px -2px rgba(99, 102, 241, 0.55)',
    }}
  />
)

const WrongQuestionBank: React.FC = () => {
  const { selectedSubject, selectedQuestionType, refreshTypeCounts, typeCountVersion } =
    useQuestionFilter()
  const { user, isAdmin, sessionKey } = useAuth()

  const canDeletePrivate = (item: UserPrivateWrong) => item.user_id === user?.id

  const [activeTab, setActiveTab] = useState<TabKey>('private')
  const [privateWrongs, setPrivateWrongs] = useState<UserPrivateWrong[]>([])
  const [publicWrongs, setPublicWrongs] = useState<PublicWrongBank[]>([])
  const [loading, setLoading] = useState(false)
  const [addModalVisible, setAddModalVisible] = useState(false)
  const [exportModalOpen, setExportModalOpen] = useState(false)
  const [detailItem, setDetailItem] = useState<UserPrivateWrong | PublicWrongBank | null>(null)
  const [detailDisplayIndex, setDetailDisplayIndex] = useState<number | undefined>()
  const [currentPage, setCurrentPage] = useState(1)
  const [totalCount, setTotalCount] = useState(0)
  const [privateTabCount, setPrivateTabCount] = useState(0)
  const [publicTabCount, setPublicTabCount] = useState(0)
  const pageSize = 10
  const prevFilterRef = useRef('')

  useEffect(() => {
    if (isAdmin) {
      setActiveTab('public')
    }
  }, [isAdmin])

  const effectiveTab: TabKey = isAdmin ? 'public' : activeTab

  const filterSignature = `${sessionKey}-${user?.id ?? ''}-${effectiveTab}-${selectedSubject ?? ''}-${selectedQuestionType ?? ''}`

  const buildFilterParams = useCallback(
    (page: number) => {
      const params: {
        skip: number
        limit: number
        subject_id?: number
        question_type_id?: number
      } = {
        skip: (page - 1) * pageSize,
        limit: pageSize,
      }
      if (selectedSubject) params.subject_id = selectedSubject
      if (selectedQuestionType && selectedQuestionType > 0) {
        params.question_type_id = selectedQuestionType
      }
      return params
    },
    [selectedSubject, selectedQuestionType]
  )

  const loadTabCounts = useCallback(async () => {
    const params = { ...buildFilterParams(1), skip: 0, limit: 1 }
    try {
      if (isAdmin) {
        const pubRes = await getPublicWrongList(params)
        if (pubRes.code === 200) {
          setPublicTabCount(pubRes.data?.total ?? 0)
        }
        return
      }
      const [privRes, pubRes] = await Promise.all([
        getPrivateWrongList(params),
        getPublicWrongList(params),
      ])
      if (privRes.code === 200) {
        setPrivateTabCount(privRes.data?.total ?? 0)
      }
      if (pubRes.code === 200) {
        setPublicTabCount(pubRes.data?.total ?? 0)
      }
    } catch (err) {
      console.error(err)
    }
  }, [buildFilterParams, isAdmin])

  const loadPrivateWrongs = useCallback(
    async (page: number) => {
      setLoading(true)
      try {
        const res = await getPrivateWrongList(buildFilterParams(page))
        if (res.code === 200 && res.data?.private_wrongs) {
          setPrivateWrongs(res.data.private_wrongs)
          const total = res.data.total ?? res.data.private_wrongs.length
          setTotalCount(total)
          setPrivateTabCount(total)
        }
      } catch (err) {
        console.error(err)
      } finally {
        setLoading(false)
      }
    },
    [buildFilterParams]
  )

  const loadPublicWrongs = useCallback(
    async (page: number) => {
      setLoading(true)
      try {
        const res = await getPublicWrongList(buildFilterParams(page))
        if (res.code === 200 && res.data?.public_wrongs) {
          setPublicWrongs(res.data.public_wrongs)
          const total = res.data.total ?? res.data.public_wrongs.length
          setTotalCount(total)
          setPublicTabCount(total)
        }
      } catch (err) {
        console.error(err)
      } finally {
        setLoading(false)
      }
    },
    [buildFilterParams]
  )

  useEffect(() => {
    const filtersChanged = prevFilterRef.current !== filterSignature
    prevFilterRef.current = filterSignature
    const pageToLoad = filtersChanged ? 1 : currentPage

    if (filtersChanged && currentPage !== 1) {
      setCurrentPage(1)
    }

    if (effectiveTab === 'private') {
      loadPrivateWrongs(pageToLoad)
    } else {
      loadPublicWrongs(pageToLoad)
    }
  }, [filterSignature, currentPage, effectiveTab, loadPrivateWrongs, loadPublicWrongs])

  useEffect(() => {
    loadTabCounts()
  }, [
    loadTabCounts,
    sessionKey,
    user?.id,
    selectedSubject,
    selectedQuestionType,
    typeCountVersion,
  ])

  const handleContribute = async (questionId: number) => {
    try {
      const res = await contributeToPublic(questionId)
      if (res.code === 200) {
        message.success('已成功贡献到公共错题库')
        loadPrivateWrongs(currentPage)
        loadTabCounts()
        refreshTypeCounts()
      }
    } catch (err) {
      console.error(err)
    }
  }

  const handleCollect = async (questionId: number) => {
    try {
      const res = await collectToPrivate(questionId)
      if (res.code === 200) {
        message.success('已成功划归到个人错题库')
        loadPublicWrongs(currentPage)
        loadTabCounts()
        refreshTypeCounts()
      }
    } catch (err) {
      console.error(err)
    }
  }

  const handleDeletePrivate = async (wrongId: number) => {
    try {
      const res = await deletePrivateWrong(wrongId)
      if (res.code === 200) {
        message.success('个人错题已删除')
        loadPrivateWrongs(currentPage)
        loadTabCounts()
        refreshTypeCounts()
      }
    } catch (err) {
      console.error(err)
    }
  }

  const handleDeletePublic = async (wrongId: number) => {
    if (!isAdmin) {
      message.warning('仅管理员可删除公共错题')
      return
    }
    try {
      const res = await deletePublicWrong(wrongId)
      if (res.code === 200) {
        message.success('已从公共错题库移除')
        loadPublicWrongs(currentPage)
        loadTabCounts()
        refreshTypeCounts()
      }
    } catch (err) {
      console.error(err)
    }
  }

  const handleRefresh = () => {
    if (effectiveTab === 'private') {
      loadPrivateWrongs(currentPage)
    } else {
      loadPublicWrongs(currentPage)
    }
    refreshTypeCounts()
    loadTabCounts()
    message.success('数据已刷新')
  }

  const privateTab = {
    key: 'private',
    label: (
      <span className="flex items-center gap-2">
        <span className="flex items-center gap-1">
          <BookOutlined />
          我的私有错题
        </span>
        <TabCountBadge count={privateTabCount} />
      </span>
    ),
    children: (
      <div className={questionListSurface}>
        <Alert
          type="info"
          showIcon
          className="mb-4"
          message="私有错题库为个人资产，仅本人可查看与删除；可贡献到公共库供他人学习。"
        />
        {loading ? (
          <div className="flex justify-center py-20">
            <Spin size="large" />
          </div>
        ) : privateWrongs.length === 0 ? (
          <Empty description="暂无个人错题，快去导入或从公共库划归吧" className="py-20" />
        ) : (
          <>
            {privateWrongs.map((item, index) => (
              <WrongQuestionCard
                key={item.id}
                item={item}
                type="private"
                displayIndex={(currentPage - 1) * pageSize + index + 1}
                showDelete={canDeletePrivate(item)}
                onDeletePrivate={handleDeletePrivate}
                onContribute={handleContribute}
                onViewDetail={(item, idx) => {
                  setDetailItem(item)
                  setDetailDisplayIndex(idx)
                }}
              />
            ))}
            <div className="flex justify-center mt-6">
              <Pagination
                current={currentPage}
                pageSize={pageSize}
                total={totalCount}
                onChange={setCurrentPage}
                showSizeChanger={false}
                showTotal={(total) => `共 ${total} 条`}
              />
            </div>
          </>
        )}
      </div>
    ),
  }

  const publicTab = {
    key: 'public',
    label: (
      <span className="flex items-center gap-2">
        <span className="flex items-center gap-1">
          <GlobalOutlined />
          全局公共错题
        </span>
        <TabCountBadge count={publicTabCount} />
      </span>
    ),
    children: (
      <div className={questionListSurface}>
        {isAdmin ? (
          <Alert
            type="info"
            showIcon
            className="mb-4"
            message="管理员仅管理公共错题库；私有错题库为各访客个人资产，不在此展示。"
          />
        ) : (
          <Alert
            type="info"
            showIcon
            className="mb-4"
            message="访客无法删除公共错题；可使用「划归」将题目加入个人库后自行管理。"
          />
        )}
        {loading ? (
          <div className="flex justify-center py-20">
            <Spin size="large" />
          </div>
        ) : publicWrongs.length === 0 ? (
          <Empty description="暂无公共错题，快去贡献吧" className="py-20" />
        ) : (
          <>
            {publicWrongs.map((item, index) => (
              <WrongQuestionCard
                key={item.id}
                item={item}
                type="public"
                displayIndex={(currentPage - 1) * pageSize + index + 1}
                showDelete={isAdmin}
                onDeletePublic={isAdmin ? handleDeletePublic : undefined}
                onCollect={handleCollect}
                onViewDetail={(item, idx) => {
                  setDetailItem(item)
                  setDetailDisplayIndex(idx)
                }}
              />
            ))}
            <div className="flex justify-center mt-6">
              <Pagination
                current={currentPage}
                pageSize={pageSize}
                total={totalCount}
                onChange={setCurrentPage}
                showSizeChanger={false}
                showTotal={(total) => `共 ${total} 条`}
              />
            </div>
          </>
        )}
      </div>
    ),
  }

  const tabItems = isAdmin ? [publicTab] : [privateTab, publicTab]

  return (
    <div className={pageContainer}>
      <div className="flex flex-wrap items-center justify-between gap-4 mb-6">
        <div className="flex items-center gap-4">
          <div className={pageHeaderIcon}>
            <DatabaseOutlined />
          </div>
          <div>
            <h1 className={pageTitle}>{isAdmin ? '公共错题库' : '错题库中心'}</h1>
            <p className={pageSubtitle}>
              {isAdmin
                ? '维护与整理全站共享的公共错题'
                : '收录每一道错题，让复习有的放矢'}
            </p>
          </div>
        </div>
        <div className="flex flex-wrap gap-2">
          <Link to="/review">
            <Button icon={<PlayCircleOutlined />}>开始复习</Button>
          </Link>
          <Button icon={<ReloadOutlined />} onClick={handleRefresh}>
            刷新数据
          </Button>
          <Button icon={<FilePdfOutlined />} onClick={() => setExportModalOpen(true)}>
            导出 PDF
          </Button>
          {!isAdmin && (
            <Button
              type="primary"
              icon={<PlusOutlined />}
              onClick={() => setAddModalVisible(true)}
            >
              导入错题
            </Button>
          )}
        </div>
      </div>

      <Tabs
        activeKey={effectiveTab}
        onChange={(key) => {
          if (!isAdmin) {
            setActiveTab(key as TabKey)
            setCurrentPage(1)
          }
        }}
        items={tabItems}
        className="w-full"
      />

      <AddQuestionModal
        visible={addModalVisible}
        onClose={() => setAddModalVisible(false)}
        onSuccess={() => {
          setCurrentPage(1)
          loadPrivateWrongs(1)
          loadTabCounts()
          refreshTypeCounts()
        }}
      />

      <QuestionDetailModal
        open={!!detailItem}
        item={detailItem}
        displayIndex={detailDisplayIndex}
        onClose={() => {
          setDetailItem(null)
          setDetailDisplayIndex(undefined)
        }}
      />

      <ExportPdfModal
        open={exportModalOpen}
        onClose={() => setExportModalOpen(false)}
        defaultSubjectId={selectedSubject}
        defaultQuestionTypeId={selectedQuestionType}
      />
    </div>
  )
}

export default WrongQuestionBank
