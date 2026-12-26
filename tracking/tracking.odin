#+build js
/*
Looks for the presenter in the pictures of their webcam with MediaPipe. Each tracker is a
worker of its own, which keeps lip sync independent of pose and hand inference.
*/
package tracking

import "../render/webcam"
import "../web"
import "core:slice"

// A class of MediaPipe, and the file with what it has learned.
@(private)
Model :: struct {
	class, file: string,
}

@(private, rodata)
models := [webcam.Tracker]Model {
	.Face  = {"FaceLandmarker", "face_landmarker.task"},
	.Body  = {"PoseLandmarker", "pose_landmarker_lite.task"},
	.Hands = {"HandLandmarker", "hand_landmarker.task"},
}

@(private)
tracker: webcam.Tracker
@(private)
task: web.Value

// The page names the worker after the number of the tracker and the address of the site.
main :: proc() {
	name := web.get_text(web.global, "name")
	tracker = webcam.Tracker(name[0] - '0')
	model := models[tracker]

	base, options := web.construct("Object"), web.construct("Object")
	web.set(base, "modelAssetPath", web.get(web.construct("URL", model.file, name[2:]), "href"))
	web.set(options, "baseOptions", base)
	web.set(options, "runningMode", "VIDEO")
	switch tracker {
	case .Face:
		web.set(options, "outputFaceBlendshapes", true)
		web.set(options, "outputFacialTransformationMatrixes", true)
	case .Hands:
		web.set(options, "numHands", 2)
	case .Body:
	}
	class := web.ask(web.get(web.global, "Reflect"), "get", web.get(web.global, "vision"), model.class)
	files := web.get(web.get(web.global, "vision"), "files")
	web.then(web.ask(class, "createFromOptions", files, options), nil, proc(_: rawptr, created: web.Value) {
		task = web.keep(created)
		web.set(web.global, "onmessage", web.listener(on_picture))
		message := web.construct("Object")
		web.set(message, "ready", true)
		web.call(web.global, "postMessage", message)
	}, proc(_: rawptr, error: web.Value) {
		tell_error(error)
	})
}

@(private)
tell_error :: proc(error: web.Value) {
	message := web.construct("Object")
	web.set(message, "error", web.text(error))
	web.call(web.global, "postMessage", message)
}

@(private)
on_picture :: proc(_: rawptr, event: web.Value) {
	data := web.get(event, "data")
	frame := web.get(data, "frame")
	defer web.call(frame, "close")
	found, ok := web.attempt(task, "detectForVideo", frame, web.get_number(data, "time"))
	if !ok {
		tell_error(found)
		return
	}
	// Empty if there is nobody.
	answer: []f64
	face: webcam.Face_Result
	body: webcam.Body_Result
	hands: [2]webcam.Hand_Result
	switch tracker {
	case .Face:
		if read_face(found, frame, &face) {
			answer = numbers(&face)
		}
	case .Body:
		if read_body(found, &body) {
			answer = numbers(&body)
		}
	case .Hands:
		answer = slice.reinterpret([]f64, hands[:read_hands(found, &hands)])
	}
	message := web.construct("Object")
	web.set(message, "answer", answer)
	web.call(web.global, "postMessage", message)
}

@(private, require_results)
numbers :: proc(result: ^$T) -> []f64 {
	return slice.from_ptr((^f64)(result), size_of(T) / size_of(f64))
}

// Returns whether there is a face.
@(private, require_results)
read_face :: proc(found, frame: web.Value, result: ^webcam.Face_Result) -> bool {
	pose := web.at(web.get(found, "facialTransformationMatrixes"), 0)
	if pose == nil {
		return false
	}
	result.size = {web.get_number(frame, "displayWidth"), web.get_number(frame, "displayHeight")}
	columns := web.get(pose, "data")
	for &number, i in (^[16]f64)(&result.pose) {
		number = web.number(web.at(columns, i))
	}
	read_points(web.at(web.get(found, "faceLandmarks"), 0), result.points[:])
	scores := web.get(web.at(web.get(found, "faceBlendshapes"), 0), "categories")
	for i in 0 ..< int(web.get_number(scores, "length")) {
		score := web.at(scores, i)
		result.scores[int(web.get_number(score, "index"))] = web.get_number(score, "score")
	}
	return true
}

@(private, require_results)
read_body :: proc(found: web.Value, result: ^webcam.Body_Result) -> bool {
	world := web.at(web.get(found, "worldLandmarks"), 0)
	if world == nil {
		return false
	}
	picture := web.at(web.get(found, "landmarks"), 0)
	for i in 0 ..< len(result.world) {
		result.picture[i] = read_joint(web.at(picture, i))
		result.world[i] = read_joint(web.at(world, i))
	}
	return true
}

@(private, require_results)
read_hands :: proc(found: web.Value, results: ^[2]webcam.Hand_Result) -> int {
	worlds := web.get(found, "worldLandmarks")
	count := min(int(web.get_number(worlds, "length")), len(results))
	for &result, i in results[:count] {
		side := web.at(web.at(web.get(found, "handedness"), i), 0)
		result.is_left = 1 if web.get_text(side, "categoryName") == "Left" else 0
		result.score = web.get_number(side, "score")
		read_points(web.at(web.get(found, "landmarks"), i), result.picture[:])
		read_points(web.at(worlds, i), result.world[:])
	}
	return count
}

@(private)
read_points :: proc(landmarks: web.Value, points: []webcam.Point) {
	for &point, i in points {
		point = read_joint(web.at(landmarks, i)).point
	}
}

@(private, require_results)
read_joint :: proc(landmark: web.Value) -> webcam.Joint {
	return {
		{web.get_number(landmark, "x"), web.get_number(landmark, "y"), web.get_number(landmark, "z")},
		web.get_number(landmark, "visibility"),
	}
}
