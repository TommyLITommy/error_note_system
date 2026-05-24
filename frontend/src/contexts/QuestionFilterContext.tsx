import React, { createContext, useContext, useState, useCallback } from 'react'

interface QuestionFilterContextValue {
  selectedSubject: number | null
  selectedQuestionType: number | null
  collapsed: boolean
  typeCountVersion: number
  setCollapsed: (v: boolean) => void
  onSubjectChange: (subjectId: number) => void
  onQuestionTypeChange: (typeId: number) => void
  refreshTypeCounts: () => void
}

const QuestionFilterContext = createContext<QuestionFilterContextValue | null>(null)

export const QuestionFilterProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
  const [selectedSubject, setSelectedSubject] = useState<number | null>(null)
  const [selectedQuestionType, setSelectedQuestionType] = useState<number | null>(null)
  const [collapsed, setCollapsed] = useState(false)
  const [typeCountVersion, setTypeCountVersion] = useState(0)

  const refreshTypeCounts = useCallback(() => {
    setTypeCountVersion((v) => v + 1)
  }, [])

  const onSubjectChange = useCallback((subjectId: number) => {
    setSelectedSubject(subjectId)
    setSelectedQuestionType(null)
  }, [])

  const onQuestionTypeChange = useCallback((typeId: number) => {
    setSelectedQuestionType(typeId)
  }, [])

  return (
    <QuestionFilterContext.Provider
      value={{
        selectedSubject,
        selectedQuestionType,
        collapsed,
        typeCountVersion,
        setCollapsed,
        onSubjectChange,
        onQuestionTypeChange,
        refreshTypeCounts,
      }}
    >
      {children}
    </QuestionFilterContext.Provider>
  )
}

export function useQuestionFilter() {
  const ctx = useContext(QuestionFilterContext)
  if (!ctx) {
    throw new Error('useQuestionFilter must be used within QuestionFilterProvider')
  }
  return ctx
}
