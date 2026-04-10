import { BrowserRouter, Routes, Route, Navigate } from 'react-router-dom'
import Login from './pages/Login'
import Dashboard from './pages/Dashboard'
import Collecte from './pages/Collecte'
import Sites from './pages/Sites'
import Alertes from './pages/Alertes'
import Navbar from './components/Navbar'

function Layout({ children }) {
  return (
    <div style={{ display: 'flex', minHeight: '100vh', background: '#0d1117' }}>
      <Navbar />
      <div style={{ flex: 1, marginLeft: '220px', padding: '24px', overflowY: 'auto' }}>
        {children}
      </div>
    </div>
  )
}

export default function App() {
  return (
    <BrowserRouter>
      <Routes>
        <Route path="/" element={<Navigate to="/login" />} />
        <Route path="/login" element={<Login />} />
        <Route path="/dashboard" element={<Layout><Dashboard /></Layout>} />
        <Route path="/collecte" element={<Layout><Collecte /></Layout>} />
        <Route path="/sites" element={<Layout><Sites /></Layout>} />
        <Route path="/alertes" element={<Layout><Alertes /></Layout>} />
      </Routes>
    </BrowserRouter>
  )
}