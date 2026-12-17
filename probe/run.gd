extends Node

var bounded := OS.get_environment("BOUNDED") == "1"
var logfile
var variant: String

func _fail(reason):
	push_error(reason)
	get_tree().quit(1)

func _ready():
	await get_tree().create_timer(1.0).timeout
	logfile=FileAccess.open(OS.get_environment("TRACE"),FileAccess.WRITE)
	variant=OS.get_environment("TEST_CASE")
	print("GPU ",RenderingServer.get_video_adapter_name())
	if variant not in ["named","anonymous","main_upload"]:
		_fail("queue mode")
		return
	var tasks=[]
	var until=Time.get_ticks_msec()+18000
	print("QUEUE_MAIN ",OS.get_thread_caller_id()," ",variant)
	record("start "+variant+" "+str(Engine.get_version_info().string))
	for i in range(8):
		if i>=4 and variant=="main_upload":
			break
		var th=Thread.new()
		if th.start(job.bind(i,until,variant))!=OK:
			_fail("thread start")
			return
		tasks.append(th)
	var next=Time.get_ticks_msec()
	var frames=0
	while Time.get_ticks_msec()<until:
		await get_tree().process_frame
		frames+=1
		if variant=="main_upload":
			for i in range(8):
				upload(8,frames*8+i,true)
		if Time.get_ticks_msec()>=next:
			record("frame "+str(frames))
			print("QUEUE_FRAME ",Time.get_ticks_msec()," ",frames)
			next=Time.get_ticks_msec()+300
	record("joining")
	for th in tasks:
		var result = th.wait_to_finish()
		print("QUEUE_JOIN ",result)
		record("join "+str(result))
	record("done "+str(frames))
	print("QUEUE_DONE ",frames)
	get_tree().quit()

# Only named images register a resource path.
func upload(idx:int,seq:int,named:bool):
	var pic=Image.create(32,32,false,Image.FORMAT_RGBA8)
	if named:
		pic.resource_path="res://probe_%s_%s"%[idx,seq]
	var tex=ImageTexture.create_from_image(pic)
	return tex!=null

func job(idx:int,until:int,mode:String):
	var count=0
	var names="ABCDEFGH"
	var tid=OS.get_thread_caller_id()
	print("QUEUE_WORKER ",idx," ",tid)
	var last_frame := -1
	while Time.get_ticks_msec()<until and count<36000:
		if bounded and count % 3 == 0:
			var frame := Engine.get_process_frames()
			if frame == last_frame:
				OS.delay_usec(500)
				continue
			last_frame = frame
		if idx<4:
			var file="res://Q"+names[idx*2+count%2]+".png"
			if ResourceLoader.load_threaded_request(file,"Texture2D",false)!=OK:
				return ["failed_request",idx,count]
			while ResourceLoader.load_threaded_get_status(file)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				OS.delay_usec(150)
			var tex=ResourceLoader.load_threaded_get(file)
			if tex==null:
				return ["failed_load",idx,count]
			tex=null
		else:
			if not upload(idx,count,mode=="named"):
				return ["failed_upload",idx,count]
			OS.delay_usec(500)
		count+=1
	return [idx,count]

func record(label):
	logfile.store_line("%s,queue,0,%s"%[Time.get_ticks_msec(),label])
	logfile.flush()

