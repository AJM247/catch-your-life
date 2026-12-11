import './style.css';
import Link from 'next/link';
export const metadata={title:'Catch Your Life | Meaningful connections',description:'Find someone. Build something real.'};
export default function Layout({children}){return <html lang="en"><body><header><Link className="brand" href="/">♥ Catch Your Life</Link><nav><Link href="/login">Log in</Link><Link className="button" href="/register">Join free</Link></nav></header><main>{children}</main><footer>Catch Your Life · Adults 18+ · Meaningful connections</footer></body></html>}
