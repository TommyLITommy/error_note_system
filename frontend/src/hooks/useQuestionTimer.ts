import { useEffect, useState, useRef } from 'react'

export function formatElapsed(seconds: number): string {
  const m = Math.floor(seconds / 60)
  const s = seconds % 60
  return `${String(m).padStart(2, '0')}:${String(s).padStart(2, '0')}`
}

/** 按题目 key 计时，切换题目时自动归零 */
export function useQuestionTimer(questionKey: string | number | null) {
  const [elapsed, setElapsed] = useState(0)
  const intervalRef = useRef<ReturnType<typeof setInterval> | null>(null)

  useEffect(() => {
    setElapsed(0)
    if (questionKey === null) return

    intervalRef.current = setInterval(() => {
      setElapsed((prev) => prev + 1)
    }, 1000)

    return () => {
      if (intervalRef.current) clearInterval(intervalRef.current)
    }
  }, [questionKey])

  return { elapsed, formatted: formatElapsed(elapsed) }
}
