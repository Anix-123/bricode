import { Code2, WifiOff } from 'lucide-react';
import { PageHeader } from '../components/AppShell';
import { Workbench } from '../components/Workbench';
import { useApp } from '../state/AppContext';

export function Atelier() {
  const { workshopRequest, clearWorkshopRequest } = useApp();

  return (
    <div className="page atelier-page">
      <PageHeader
        eyebrow="Atelier"
        title="Écris. Simule. Recommence."
        description="Un éditeur et un simulateur dans le même écran. Choisis un montage, modifie le code, puis appuie sur Exécuter."
      >
        <span className="offline-inline">
          <WifiOff size={15} aria-hidden="true" /> Fonctionne sans connexion
        </span>
      </PageHeader>

      <div className="atelier-tip">
        <Code2 size={16} aria-hidden="true" />
        <span>
          Le code est sauvegardé automatiquement dans ce navigateur. Utilise <strong>Départ</strong> ou <strong>Solution</strong> pour recharger le code de la leçon.
        </span>
      </div>

      <Workbench request={workshopRequest} onRequestConsumed={clearWorkshopRequest} />
    </div>
  );
}
