import time,datetime
p=time.monotonic()
while True:
    time.sleep(0.2); n=time.monotonic()
    if n-p>1.5: print(datetime.datetime.now(datetime.timezone.utc).isoformat(timespec="seconds"),"VM dung %.1f s"%(n-p),flush=True)
    p=n
