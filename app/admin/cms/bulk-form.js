'use client';
import {mutate} from './actions';
export default function BulkForm({children}){return <form action={mutate} onSubmit={e=>{const f=new FormData(e.currentTarget);if(!f.getAll('ids').length){e.preventDefault();alert('Select at least one content item.');return;}if(f.get('action')==='delete'&&!confirm('Permanently delete the selected content?'))e.preventDefault();}}>{children}</form>}
