'use client';
export default function CleanupForm({action}){return <form action={action} onSubmit={e=>{if(!window.confirm('Remove rate-limit records older than 48 hours?'))e.preventDefault()}}><button>Clean up old rate-limit records</button></form>}
