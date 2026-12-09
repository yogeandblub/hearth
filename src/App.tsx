import { BrowserRouter, Route, Routes } from 'react-router-dom'
import { Shell } from './components/Shell'
import { Home } from './pages/Home'
import { Plan } from './pages/Plan'
import { RecipePage } from './pages/Recipe'
import { StoreProvider } from './state/store'

export default function App() {
  return (
    <StoreProvider>
      <BrowserRouter basename={import.meta.env.BASE_URL}>
        <Routes>
          <Route element={<Shell />}>
            <Route index element={<Home />} />
            <Route path="plan" element={<Plan />} />
            <Route path="recipe/:id" element={<RecipePage />} />
          </Route>
        </Routes>
      </BrowserRouter>
    </StoreProvider>
  )
}
