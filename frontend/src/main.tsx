import React from 'react'
import ReactDOM from 'react-dom/client'
import { BrowserRouter } from 'react-router-dom'
import { ConfigProvider } from 'antd'
import zhCN from 'antd/locale/zh_CN'
import App from './App'
import { AuthProvider } from './contexts/AuthContext'
import AntdHoverInspector from './components/AntdHoverInspector'
import './index.css'

ReactDOM.createRoot(document.getElementById('root')!).render(
  <React.StrictMode>
    <BrowserRouter
      future={{
        v7_startTransition: true,
        v7_relativeSplatPath: true,
      }}
    >
      <ConfigProvider
        locale={zhCN}
        theme={{
          token: {
            colorPrimary: '#6366f1',
            colorInfo: '#6366f1',
            colorLink: '#6366f1',
            borderRadius: 10,
            colorTextBase: '#1e293b',
          },
          components: {
            Layout: {
              bodyBg: 'transparent',
              siderBg: 'transparent',
            },
            Menu: {
              itemBorderRadius: 10,
            },
            Card: {
              borderRadiusLG: 16,
            },
          },
        }}
      >
        <AuthProvider>
          <App />
          <AntdHoverInspector />
        </AuthProvider>
      </ConfigProvider>
    </BrowserRouter>
  </React.StrictMode>,
)
