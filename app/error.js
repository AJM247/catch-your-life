'use client';
export default function ErrorPage({reset}){return <section className="panel"><h1>Something went wrong</h1><p>Please try again. If the problem persists, contact support.</p><button onClick={reset}>Try again</button></section>}
