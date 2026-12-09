import { BrowserRouter, Route, Routes } from 'react-router-dom'
import { Shell } from './components/Shell'
import { Home } from './pages/Home'
import { RecipePage } from './pages/Recipe'

export default function App() {
  return (
    <BrowserRouter>
      <Routes>
        <Route element={<Shell />}>
          <Route index element={<Home />} />
          <Route path="recipe/:id" element={<RecipePage />} />
        </Route>
      </Routes>
    </BrowserRouter>
  )
}
