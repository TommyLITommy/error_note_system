import React from 'react'
import { Layout } from 'antd'
import { Outlet } from 'react-router-dom'
import Sidebar from '../components/Sidebar'
import { QuestionFilterProvider, useQuestionFilter } from '../contexts/QuestionFilterContext'

const { Content } = Layout

const AppLayoutInner: React.FC = () => {
  const {
    selectedSubject,
    selectedQuestionType,
    collapsed,
    setCollapsed,
    onSubjectChange,
    onQuestionTypeChange,
  } = useQuestionFilter()

  return (
    <Layout className="min-h-screen">
      <Sidebar
        selectedSubject={selectedSubject}
        selectedQuestionType={selectedQuestionType}
        onSubjectChange={onSubjectChange}
        onQuestionTypeChange={onQuestionTypeChange}
        collapsed={collapsed}
        onCollapse={setCollapsed}
      />
      <Layout>
        <Content className="p-6 bg-gray-50">
          <Outlet />
        </Content>
      </Layout>
    </Layout>
  )
}

const AppLayout: React.FC = () => (
  <QuestionFilterProvider>
    <AppLayoutInner />
  </QuestionFilterProvider>
)

export default AppLayout
