import * as React from 'react'

/**
 * Vite sandbox shim for Next.js's `<Link>`.
 *
 * Registry components (skiper-ui, react-bits, some shadcn blocks) are authored against Next.js.
 * This lab is a plain Vite app, so we render a native anchor and keep the vendored component
 * otherwise byte-identical to upstream.
 */
type LinkProps = React.AnchorHTMLAttributes<HTMLAnchorElement> & { href: string }

export default function Link({ href, children, ...rest }: LinkProps) {
  return (
    <a href={href} {...rest}>
      {children}
    </a>
  )
}
