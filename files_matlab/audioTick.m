
function audioTick(fig)
% AUDIOTICK
% Continuous block-based polyphonic audio generation.
% Compatible with MATLAB R2022 and Audio Toolbox.

if ~isgraphics(fig)
    return;
end

a = guidata(fig);

%% BASIC SETTINGS

fs = a.fs;
N = a.blockSize;

numberOfNotes = length(a.frequencies);
n = (0:N-1)';

% Always generate exactly N samples.
mix = zeros(N,1);

attackSamples = max(1,round(0.005*fs));
releaseSamples = max(1,round(0.050*fs));

%% GENERATE POLYPHONIC NOTES

for k = 1:numberOfNotes

    oldGain = a.gain(k);

    if a.active(k)
        targetGain = 1;
        rampSamples = attackSamples;
    else
        targetGain = 0;
        rampSamples = releaseSamples;
    end

    ramp = min((1:N)'/rampSamples,1);

    envelope = oldGain + ...
        (targetGain-oldGain).*ramp;

    a.gain(k) = envelope(end);

    if a.active(k) || a.gain(k) > 0.0001

        phaseVector = a.phase(k) + ...
            2*pi*a.frequencies(k)*n/fs;

        noteSignal = generateNote( ...
            phaseVector,a.waveform);

        noteSignal = noteSignal(:);

        noteSignal = envelope.*noteSignal;

        mix = mix + noteSignal;

        % Maintain phase continuity.
        a.phase(k) = mod( ...
            a.phase(k) + ...
            2*pi*a.frequencies(k)*N/fs, ...
            2*pi);

    end

end

%% NORMALIZE POLYPHONIC OUTPUT

activeGain = sum(a.gain);

if activeGain > 1
    mix = mix/activeGain;
end

%% APPLY VOLUME

mix = a.volume*mix;

%% APPLY FILTER

[mix,a.lpState] = applyPianoFilter( ...
    mix,a.filterMode,a.cutoff,fs,a.lpState);

%% PREVENT CLIPPING

mix = max(-0.98,min(0.98,mix));

%% ENSURE FIXED AUDIO BLOCK SIZE

mix = mix(:);

if length(mix) ~= N

    error('Audio block must contain exactly %d samples.',N);

end

%% SEND AUDIO TO REALTEK SPEAKER

try

    if ~isempty(a.writer)

        a.writer(mix);

    end

catch ME

    if ~a.audioErrorShown

        a.audioErrorShown = true;

        fprintf(2,'\nDIGITAL PIANO AUDIO ERROR:\n');
        fprintf(2,'%s\n\n',ME.message);

    end

end

%% UPDATE WAVEFORM BUFFER

a.plotBuffer = [a.plotBuffer(N+1:end); mix];

a.tickCount = a.tickCount + 1;

%% SAVE UPDATED STATE

guidata(fig,a);

%% UPDATE GRAPHS EVERY FIVE BLOCKS

if mod(a.tickCount,5) == 0

    try

        if isgraphics(a.axWave) && isgraphics(a.axFFT)

            plotTime = ...
                (0:length(a.plotBuffer)-1)'/fs;

            % Waveform graph

            if isgraphics(a.waveLine)

                set(a.waveLine, ...
                    'XData',plotTime, ...
                    'YData',a.plotBuffer);

            end

            xlim(a.axWave, ...
                [max(0,plotTime(end)-0.10), ...
                plotTime(end)+0.001]);

            % Frequency spectrum graph

            [frequencyAxis,magnitude] = ...
                calculateSpectrum(a.plotBuffer,fs);

            if isgraphics(a.fftLine)

                set(a.fftLine, ...
                    'XData',frequencyAxis, ...
                    'YData',magnitude);

            end

            xlim(a.axFFT,[0 5000]);

            drawnow limitrate;

        end

    catch ME

        fprintf(2,'\nPLOT UPDATE ERROR:\n%s\n\n',ME.message);

    end

end

end
