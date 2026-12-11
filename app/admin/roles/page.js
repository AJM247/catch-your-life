import {supabase} from '../../../lib/supabase';
import RoleManager from './role-manager';
export default async function Page({searchParams}){
 const p=await searchParams,s=await supabase();
 const {data:{user}}=await s.auth.getUser();
 const {data,error}=await s.rpc('stage8_data',{section:'roles'});
 if(error||!data)return <p role="alert">Unable to load administrator roles. Super Administrator access is required.</p>;
 return <section className="roles-admin"><h1>Administrator roles</h1><p>Manage administrator access and responsibilities.</p>{p.error&&<p role="alert">Role assignment failed. Check the member ID and permissions.</p>}{p.ok&&<p role="status">Administrator role saved.</p>}<RoleManager rows={data.rows||[]} current={user?.id}/></section>;
}
