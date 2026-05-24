import React from 'react'
import { Routes, Route, Navigate } from 'react-router-dom'
import AppLayout from './layouts/AppLayout'
import WrongQuestionBank from './pages/WrongQuestionBank'
import ReviewSession from './pages/ReviewSession'

const App: React.FC = () => {
  return (
    <Routes>
      <Route element={<AppLayout />}>
        <Route path="/" element={<WrongQuestionBank />} />
        <Route path="/review" element={<ReviewSession />} />
        <Route path="*" element={<Navigate to="/" replace />} />
      </Route>
    </Routes>
  )
}

export default App
