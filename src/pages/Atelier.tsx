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
        description="Un éditeur et un simulateur dans le même écran. Choisis un montage ou ouvre le Labo, place les composants, relie les fils, modifie le code, puis appuie sur Exécuter."
      >
        <span className="offline-inline">
          <WifiOff size={15} aria-hidden="true" /> Fonctionne sans connexion
        </span>
      </PageHeader>

      <div className="atelier-tip">
        <Code2 size={16} aria-hidden="true" />
        <span>
          Le code, les montages et le labo sont sauvegardés automatiquement dans ce navigateur. En mode <strong>Labo</strong>, ajoute tes composants, déplace-les sur la planche et relie leurs bornes à la carte en glissant d’une borne à une autre (ou en touchant deux bornes).
        </span>
      </div>

      <Workbench request={workshopRequest} onRequestConsumed={clearWorkshopRequest} />
    </div>
  );
}
