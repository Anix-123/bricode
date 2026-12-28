import { useEffect, useState, type ReactNode } from 'react';
import { NavLink, useLocation, useNavigate } from 'react-router-dom';
import { BarChart3, Code2, Download, LayoutDashboard, Map, WifiOff } from 'lucide-react';
import { Logo } from './Logo';

const NAV_ITEMS = [
  { to: '/', label: 'Tableau de bord', mobileLabel: 'Accueil', icon: LayoutDashboard, end: true },
  { to: '/parcours', label: 'Parcours', mobileLabel: 'Parcours', icon: Map, end: false },
  { to: '/atelier', label: 'Atelier', mobileLabel: 'Atelier', icon: Code2, end: false },
  { to: '/progres', label: 'Progrès', mobileLabel: 'Progrès', icon: BarChart3, end: false }
];

interface BeforeInstallPromptEvent extends Event {
  prompt: () => Promise<void>;
  userChoice: Promise<{ outcome: 'accepted' | 'dismissed' }>;
}

function useInstallPrompt() {
  const [deferred, setDeferred] = useState<BeforeInstallPromptEvent | null>(null);
  const [installed, setInstalled] = useState(false);

  useEffect(() => {
    const onPrompt = (event: Event) => {
      event.preventDefault();
      setDeferred(event as BeforeInstallPromptEvent);
    };
    const onInstalled = () => {
      setInstalled(true);
      setDeferred(null);
    };
    window.addEventListener('beforeinstallprompt', onPrompt);
    window.addEventListener('appinstalled', onInstalled);
    return () => {
      window.removeEventListener('beforeinstallprompt', onPrompt);
      window.removeEventListener('appinstalled', onInstalled);
    };
  }, []);

  const install = async () => {
    if (!deferred) return;
    await deferred.prompt();
    const choice = await deferred.userChoice;
    if (choice.outcome === 'accepted') setInstalled(true);
    setDeferred(null);
  };

  return { canInstall: Boolean(deferred) && !installed, installed, install };
}

export function AppShell({ children }: { children: ReactNode }) {
  const location = useLocation();
  const navigate = useNavigate();
  const { canInstall, install } = useInstallPrompt();

  useEffect(() => {
    window.scrollTo({ top: 0, behavior: 'instant' as ScrollBehavior });
  }, [location.pathname]);

  return (
    <div className="app-shell">
      <aside className="sidebar" aria-label="Navigation principale">
        <div className="sidebar-top">
          <Logo onClick={() => navigate('/')} />
          <nav className="side-nav">
            <p className="nav-caption">Ton espace</p>
            {NAV_ITEMS.map(({ to, label, icon: Icon, end }) => (
              <NavLink
                key={to}
                to={to}
                end={end}
                className={({ isActive }) => `side-link${isActive ? ' is-active' : ''}`}
              >
                <Icon size={19} strokeWidth={2.1} aria-hidden="true" />
                <span>{label}</span>
              </NavLink>
            ))}
          </nav>
        </div>

        <div className="sidebar-bottom">
          <div className="offline-card">
            <div className="offline-card-head">
              <span className="offline-icon">
                <WifiOff size={17} aria-hidden="true" />
              </span>
              <span>100 % hors ligne</span>
            </div>
            <p>Les leçons, le code et le simulateur restent dans ton appareil. Aucune connexion n’est nécessaire.</p>
            {canInstall ? (
              <button type="button" className="install-btn" onClick={install}>
                <Download size={15} aria-hidden="true" /> Installer Bricode
              </button>
            ) : (
              <span className="offline-foot">Installable depuis le navigateur</span>
            )}
          </div>
          <p className="sidebar-signature">Fabriqué pour les curieux · v1.0</p>
        </div>
      </aside>

      <header className="mobile-top">
        <Logo onClick={() => navigate('/')} />
        <span className="offline-chip">
          <WifiOff size={14} aria-hidden="true" /> Hors ligne
        </span>
      </header>

      <main className="main-area">{children}</main>

      <nav className="bottom-nav" aria-label="Navigation mobile">
        {NAV_ITEMS.map(({ to, mobileLabel, icon: Icon, end }) => (
          <NavLink
            key={to}
            to={to}
            end={end}
            className={({ isActive }) => `bottom-link${isActive ? ' is-active' : ''}`}
          >
            <span className="bottom-icon">
              <Icon size={20} strokeWidth={2.1} aria-hidden="true" />
            </span>
            <span>{mobileLabel}</span>
          </NavLink>
        ))}
      </nav>
    </div>
  );
}

export function PageHeader({
  eyebrow,
  title,
  description,
  children
}: {
  eyebrow?: string;
  title: string;
  description?: string;
  children?: ReactNode;
}) {
  return (
    <header className="page-header">
      <div>
        {eyebrow && <p className="eyebrow">{eyebrow}</p>}
        <h1>{title}</h1>
        {description && <p className="page-description">{description}</p>}
      </div>
      {children && <div className="page-header-actions">{children}</div>}
    </header>
  );
}

