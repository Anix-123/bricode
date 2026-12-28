import { lazy, Suspense } from 'react';
import { HashRouter, Navigate, Route, Routes } from 'react-router-dom';
import { AppShell } from './components/AppShell';
import { AppProvider } from './state/AppContext';
import { Dashboard } from './pages/Dashboard';
import { Parcours } from './pages/Parcours';
import { Lecon } from './pages/Lecon';
import { Progres } from './pages/Progres';

// L'éditeur de code et le simulateur ne sont chargés que lorsqu'on ouvre l'atelier.
const Atelier = lazy(() => import('./pages/Atelier').then((module) => ({ default: module.Atelier })));

function AtelierFallback() {
  return (
    <div className="page-loading" role="status">
      <span className="loading-dot" aria-hidden="true" />
      Chargement de l’atelier…
    </div>
  );
}

export default function App() {
  return (
    <HashRouter>
      <AppProvider>
        <AppShell>
          <Suspense fallback={<AtelierFallback />}>
            <Routes>
              <Route path="/" element={<Dashboard />} />
              <Route path="/parcours" element={<Parcours />} />
              <Route path="/lecon/:slug" element={<Lecon />} />
              <Route path="/atelier" element={<Atelier />} />
              <Route path="/progres" element={<Progres />} />
              <Route path="*" element={<Navigate to="/" replace />} />
            </Routes>
          </Suspense>
        </AppShell>
      </AppProvider>
    </HashRouter>
  );
}
