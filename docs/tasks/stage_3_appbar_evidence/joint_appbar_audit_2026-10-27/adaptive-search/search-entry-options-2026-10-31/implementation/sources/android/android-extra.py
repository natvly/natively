import pathlib
exec(open(pathlib.Path(__file__).with_name('android-driver.py')).read().split("for mode in ['adaptive automatic'")[0])
out=pathlib.Path('/tmp/natively-entry-android-extra');out.mkdir(exist_ok=True)
run('shell','am','force-stop','com.natively.acceptance.searchacceptance')
run('shell','am','start','-n','com.natively.acceptance.searchacceptance/com.natively.counter.MainActivity')
tap('none automatic');tap('Open leading');wait('Close search')
def query(value):
 t=tree();ed=[n for n in t.iter('node') if n.get('class')=='android.widget.EditText'];assert len(ed)==1
 tapnode(ed[0]);run('shell','input','keycombination','113','29');run('shell','input','text',value)
query('report');wait('report report result');shot('direct-light')
tap('Change active style');shot('explicit-style');tap('Change active style');tap('Change active theme');wait('report report result');shot('dark-cleared')
tap('Change active theme');query('error');wait('Unable to load documents');shot('error')
query('empty');wait('No documents');shot('empty');query('team');wait('team report result')
tap('Close search');wait('Open search')
tap('Open action');wait('Close search');tap('Close search');wait('Retention false');tap('Retention false')
for _ in range(2):tap('Open search');wait('Close search');tap('Close search');wait('Open search')
tap('Inspect counts');wait('Mounts 3 disposals 2');wait('Submission 0 activation 0 leading 1 action 1');shot('retained-counts')
tap('Retention true');tap('Inspect counts');wait('Mounts 3 disposals 3');tap('Return home');wait('Search entries')
print('PASS leading/actions, theme/style clearing, error/empty, retained/disposed reopening counts',flush=True)
