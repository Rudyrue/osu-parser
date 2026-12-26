import sys.io.File;
using StringTools;

@:structInit
@:publicFields
class TimingPoint {
	var time:Int = 0;
	var tempo:Float = 120;
	var beatsPerMeasure:Int = 4;
}

@:structInit
@:publicFields
class NoteData {
	var time:Int = 0;
	var lane:Int = 0;
	var length:Int = 0;
}

class OsuMania {
	public function new() {}

	function getPairs(text:String, separator:String):Array<String> {
		var separatorIndex:Int = text.indexOf(separator);
		
		return [
			text.substr(0, separatorIndex),
			text.substr(separatorIndex + separator.length, text.length)
		];
	}

	// General
	var audioFilename:String = '';
	var audioLeadIn:Int = 0;
	var previewTime:Int = -1;
	var countdown:Int = 0;
	var sampleSet:String = 'None';
	var stackLeniency:Float = 0.7;
	var letterboxInBreaks:Bool = false;
	var specialStyle:Bool = false;
	var widescreenStoryboard:Bool = false;

	// Metadata
	var title:String = '';
	var titleUnicode:String = '';
	var artist:String = '';
	var artistUnicode:String = '';
	var creator:String = '';
	var version:String = '';
	var source:String = '';
	var tags:Array<String> = [];
	var beatmapID:Int = 0;
	var beatmapSetID:Int = -1;

	// Difficulty
	var hpDrainRate:Float = 5;
	var circleSize:Int = 4; // key count
	var overallDifficulty:Float = 5;
	var approachRate:Float = 5;
	var sliderMultiplier:Float = 1.4;
	var sliderTickRate:Float = 1;

	// etc
	var offset:Int = 0;
	var hitObjects:Array<NoteData> = [];
	var timingPoints:Array<TimingPoint> = [];

	public function load(file:String) {
		var content:String = File.getContent(file);

		var section:String = '';

		for (line in content.split('\n')) {
			if (line.length <= 2) continue;
			if (line == 'osu file format') continue;
			if (line.startsWith('//')) continue;

			if (line.startsWith('[')) {
				section = line.substr(1, line.length - 3);
				continue;
			}

			switch section {
				case 'General':
					var pairs = getPairs(line, ': ');
					var key:String = pairs[0];
					var value:String = pairs[1];

					// 3 == mania
					//if (key == 'Mode' && value != '3') break;

					parseGeneral(key, value);

				case 'Editor':
	
				case 'Metadata':
					var pairs = getPairs(line, ':');
					parseMetadata(pairs[0], pairs[1]);
	
				case 'Difficulty':
					var pairs = getPairs(line, ':');
					parseDifficulty(pairs[0], pairs[1]);

				case 'Events':

				case 'TimingPoints':
					var values:Array<String> = [for (value in line.split(',')) {
						value.trim();
					}];
	
					var uninherited:Bool = Std.parseInt(values[6]) == 1;
					if (!uninherited) continue;

					var time:Int = Std.parseInt(values[0]);
					var beatLength:Float = Std.parseFloat(values[1]);
					var beatsPerMeasure:Int = Std.parseInt(values[2]);

					timingPoints.push({
						time: time,
						tempo: 60000 / beatLength,
						beatsPerMeasure: beatsPerMeasure
					});

				case 'HitObjects':
					var values:Array<String> = [for (value in line.split(',')) {
						value.trim();
					}];

					var x:Float = Std.parseFloat(values[0]);
					var time:Int = Std.parseInt(values[2]);
					var type:Int = Std.parseInt(values[3]);

					var length:Int = 0;
					if (type == 128) {
						length = Std.parseInt(values[5]) - time;
					}

					hitObjects.push({
						time: time,
						lane: Math.floor(x * circleSize / 512),
						length: length
					});

				default:
			}
		}

		// this is probably not a good way of detecting offset
		// but this is how osu exports it as so
		// there's not really any other way
		for (i => point in timingPoints) {
			if (i == 0) offset = point.time;
			point.time -= offset;
		}

		for (note in hitObjects) note.time -= offset;

		Sys.println('General');
		Sys.println('Offset: ' + offset + 'ms');
		Sys.println('Audio filename: ' + audioFilename);
		Sys.println('Audio lead-in: ' + audioLeadIn + 'ms');
		Sys.println('Preview time: ' + previewTime + 'ms');
		Sys.println('Countdown type: ' + countdown);
		Sys.println('Sample set: ' + sampleSet);
		Sys.println('Stack leniency: ' + stackLeniency);
		Sys.println('Letterboxes in breaks: ' + letterboxInBreaks);
		Sys.println('Special style: ' + specialStyle);
		Sys.println('Widescreen storyboard: ' + widescreenStoryboard);
		Sys.println('');
		Sys.println('');

		Sys.println('Metadata');
		Sys.println('Title: ' + title);
		Sys.println('Title (Unicode): ' + titleUnicode);
		Sys.println('Artist: ' + artist);
		Sys.println('Artist (Unicode): ' + artistUnicode);
		Sys.println('Creator: ' + creator);
		Sys.println('Version: ' + version);
		Sys.println('Source: ' + source);
		Sys.println('Tags: ' + tags);
		Sys.println('Beatmap ID: ' + beatmapID);
		Sys.println('Beatmap Set ID: ' + beatmapSetID);
		Sys.println('');
		Sys.println('');

		Sys.println('Difficulty');
		Sys.println('HP drain rate: ' + hpDrainRate);
		Sys.println('Circle size: ' + circleSize);
		Sys.println('Overall difficulty: ' + overallDifficulty);
		Sys.println('Approach rate: ' + approachRate);
		Sys.println('Slider multiplier: ' + sliderMultiplier);
		Sys.println('Slider tick rate: ' + sliderTickRate);
		Sys.println('');
		Sys.println('');

		Sys.println('Timing Points');
		for (point in timingPoints) {
			Sys.println('Time: ' + point.time + 'ms');
			Sys.println('Tempo: ' + point.tempo);
			Sys.println('');
		}
		Sys.println('');

		if (hitObjects.length > 1000) Sys.println(hitObjects.length + ' hit objects');
		else {
			Sys.println('Hit Objects');
			for (note in hitObjects) {
				Sys.println('Time: ' + note.time + 'ms (' + (note.time + offset) + 'ms)');
				Sys.println('Lane: ' + note.lane);
				Sys.println('Length: ' + note.length + 'ms');
				Sys.println('');
			}
		}
	}

	function parseGeneral(key:String, value:String) {
		switch key {
			case 'AudioFilename': audioFilename = value;
			case 'AudioLeadIn': audioLeadIn = Std.parseInt(value);
			case 'PreviewTime': previewTime = Std.parseInt(value);
			case 'Countdown': countdown = Std.parseInt(value);
			case 'SampleSet': sampleSet = value;
			case 'StackLeniency': stackLeniency = Std.parseFloat(value);
			case 'LetterboxInBreaks': letterboxInBreaks = Std.parseInt(value) == 1;
			case 'SpecialStyle': specialStyle = Std.parseInt(value) == 1;
			case 'WidescreenStoryboard': widescreenStoryboard = Std.parseInt(value) == 1;
		}
	}

	function parseMetadata(key:String, value:String) {
		switch key {
			case 'Title': title = value;
			case 'TitleUnicode': titleUnicode = value;
			case 'Artist': artist = value;
			case 'ArtistUnicode': artistUnicode = value;
			case 'Creator': creator = value;
			case 'Version': version = value;
			case 'Source': source = value;

			// have to do this otherwise haxe will shit itself
			// because \n or whatever (fucking dumb)
			case 'Tags': 
				for (tag in value.split(' ')) {
					tags.push(tag.trim());
				}

			case 'BeatmapID': beatmapID = Std.parseInt(value);
			case 'BeatmapSetID': beatmapSetID = Std.parseInt(value);
		}
	}

	function parseDifficulty(key:String, value:String) {
		switch key {
			case 'HPDrainRate': hpDrainRate = Std.parseFloat(value);
			case 'CircleSize': circleSize = Std.parseInt(value);
			case 'OverallDifficulty': overallDifficulty = Std.parseFloat(value);
			case 'ApproachRate': approachRate = Std.parseFloat(value);
			case 'SliderMultiplier': sliderMultiplier = Std.parseFloat(value);
			case 'SliderTickRate': sliderTickRate = Std.parseFloat(value);
		}
	}
}