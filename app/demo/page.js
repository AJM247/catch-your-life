import {member} from '../../lib/member';
import Lounge from './lounge';
export const metadata={title:'Fictional demo lounge',robots:{index:false,follow:false}};
export default async function Page(){const {s}=await member();const {data,error}=await s.rpc('stage129_read',{admin_mode:false});if(error)return <section className="panel">Demo lounge unavailable.</section>;if(!data?.settings?.enabled)return <section className="panel">Demo lounge is disabled.</section>;return <Lounge data={data}/>;}
