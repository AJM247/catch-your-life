import Link from 'next/link';
import {login} from '../actions';
export default async function Page({searchParams}){const q=await searchParams;return <section className="panel"><h1>Welcome back</h1><p>Continue your journey toward a meaningful connection.</p>{q.error&&<p role="alert">{q.error}</p>}{q.notice&&<p>{q.notice}</p>}<form action={login}><label>Email<input name="email" type="email" required/></label><label>Password<input name="password" type="password" required/></label><button>Log in</button></form><p>New here? <Link href="/register">Join free</Link></p></section>}
