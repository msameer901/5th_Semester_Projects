function [noteNames,frequencies,midiNotes] = generateFrequencies()
% GENERATEFREQUENCIES
% Generates 25 notes from C4 to C6.

midiNotes = 60:84;

frequencies = 440 .* 2.^((midiNotes-69)/12);

noteNames = {
    'C4'
    'C#4'
    'D4'
    'D#4'
    'E4'
    'F4'
    'F#4'
    'G4'
    'G#4'
    'A4'
    'A#4'
    'B4'
    'C5'
    'C#5'
    'D5'
    'D#5'
    'E5'
    'F5'
    'F#5'
    'G5'
    'G#5'
    'A5'
    'A#5'
    'B5'
    'C6'
};

end