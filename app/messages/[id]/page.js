import {member} from '../../../lib/member';import Chat from '../chat';
export default async function Page({params}){const {s,user}=await member();const {id}=await params;const {data}=await s.rpc('stage7_allowed',{peer:id});if(!data)return <section className="panel">Conversation unavailable.</section>;return <Chat me={user.id} peer={id}/>}
