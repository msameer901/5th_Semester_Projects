function y = generateNote(phase,waveform)
% GENERATENOTE
% Generates sine, square, or sawtooth waveforms.

switch lower(waveform)

    case 'sine'
        y = sin(phase);

    case 'square'
        y = sign(sin(phase));

    case 'sawtooth'
        y = 2*mod(phase/(2*pi),1)-1;

    otherwise
        error('Invalid waveform selection: %s',waveform);

end

y = y(:);

end