import {member} from '../../lib/member';
import Inbox from './inbox';
export default async function Page(){const {user}=await member();return <Inbox me={user.id} archived={false}/>}
