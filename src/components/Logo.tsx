export function LogoMark({ size = 38 }: { size?: number }) {
  return (
    <svg width={size} height={size} viewBox="0 0 64 64" aria-hidden="true" className="logo-mark">
      <rect width="64" height="64" rx="17" fill="#ff6b35" />
      <rect x="18" y="18" width="28" height="28" rx="7" fill="#18231f" />
      <path d="M25 32h14M32 25v14" stroke="#fff8ec" strokeWidth="4" strokeLinecap="round" />
      <g stroke="#18231f" strokeWidth="3.5" strokeLinecap="round">
        <path d="M25 13v5M32 13v5M39 13v5M25 46v5M32 46v5M39 46v5" />
        <path d="M13 25h5M13 32h5M13 39h5M46 25h5M46 32h5M46 39h5" />
      </g>
    </svg>
  );
}

export function Logo({ onClick }: { onClick?: () => void }) {
  const content = (
    <>
      <LogoMark />
      <span className="logo-text">
        <span className="logo-name">Bricode</span>
        <span className="logo-tag">Atelier Arduino</span>
      </span>
    </>
  );
  if (onClick) {
    return (
      <button type="button" className="logo logo-button" onClick={onClick} aria-label="Bricode, retour à l’accueil">
        {content}
      </button>
    );
  }
  return <div className="logo">{content}</div>;
}
