import {supabase} from '../../../lib/supabase';
import Link from 'next/link';
import Manager from './manager';
export default async function Page({searchParams}){
 const s=await supabase(); const q=await searchParams;
 const {data:role}=await s.rpc('stage8_role');
 if(role!=='super')return <section className="panel"><h1>Access denied</h1><p>Super Admin access is required.</p></section>;
 const {data,error}=await s.rpc('stage129_read',{admin_mode:true});
 if(error||!data?.settings||!Array.isArray(data.profiles))return <section className="panel"><h1>Demo profiles unavailable</h1><p>{error?.code==='PGRST202'||error?.code==='42P01'?'Check that the Stage 12.9 SQL migration has been applied to this database.':'Check your administrator permissions and database configuration.'}</p><Link href="/admin/demo">Retry</Link></section>;
 return <Manager key={JSON.stringify(data)+String(q.result)} data={data} result={q.result}/>;
}
