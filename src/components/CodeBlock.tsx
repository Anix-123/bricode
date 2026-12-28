import { useState, type ReactNode } from 'react';
import { Check, Copy } from 'lucide-react';

const TOKEN_PATTERN =
  /(\/\/.*$)|("(?:[^"\\]|\\.)*")|(#\w+)|(\b(?:void|int|const|if|else|for|while|return|true|false|byte|long|float|double|bool|char|String|unsigned)\b)|(\b\d+(?:\.\d+)?\b)|([A-Za-z_]\w*)(?=\s*\()/gm;

/** Coloration syntaxique légère, sans dépendance, pour les exemples de leçon. */
export function highlightArduino(code: string): ReactNode[] {
  const nodes: ReactNode[] = [];
  let lastIndex = 0;
  let match: RegExpExecArray | null;
  let key = 0;
  TOKEN_PATTERN.lastIndex = 0;

  while ((match = TOKEN_PATTERN.exec(code)) !== null) {
    if (match.index > lastIndex) {
      nodes.push(<span key={key++}>{code.slice(lastIndex, match.index)}</span>);
    }
    const [token, comment, str, pre, keyword, num, fn] = match;
    const className = comment
      ? 'tok-comment'
      : str
        ? 'tok-string'
        : pre
          ? 'tok-pre'
          : keyword
            ? 'tok-keyword'
            : num
              ? 'tok-number'
              : fn
                ? 'tok-fn'
                : undefined;
    nodes.push(
      <span className={className} key={key++}>
        {token}
      </span>
    );
    lastIndex = match.index + token.length;
  }
  if (lastIndex < code.length) nodes.push(<span key={key++}>{code.slice(lastIndex)}</span>);
  return nodes;
}

interface CodeBlockProps {
  code: string;
  filename?: string;
  footer?: ReactNode;
  label?: string;
}

export function CodeBlock({ code, filename = 'exemple.ino', footer, label }: CodeBlockProps) {
  const [copied, setCopied] = useState(false);

  const copy = async () => {
    try {
      await navigator.clipboard.writeText(code);
      setCopied(true);
      window.setTimeout(() => setCopied(false), 1800);
    } catch {
      setCopied(false);
    }
  };

  return (
    <div className="codeblock">
      <div className="codeblock-head">
        <span className="codeblock-file">
          <span className="codeblock-dots" aria-hidden="true">
            <i />
            <i />
            <i />
          </span>
          <span className="mono">{filename}</span>
          {label && <span className="codeblock-label">{label}</span>}
        </span>
        <button type="button" className="code-copy" onClick={copy} aria-label="Copier le code">
          {copied ? <Check size={15} aria-hidden="true" /> : <Copy size={15} aria-hidden="true" />}
          {copied ? 'Copié !' : 'Copier'}
        </button>
      </div>
      <pre className="codeblock-body" tabIndex={0} aria-label={`Code Arduino : ${filename}`}>
        <code>{highlightArduino(code)}</code>
      </pre>
      {footer && <div className="codeblock-footer">{footer}</div>}
    </div>
  );
}
