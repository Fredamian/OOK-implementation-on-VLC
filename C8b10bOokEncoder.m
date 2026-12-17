classdef C8b10bOokEncoder < AbstractEncoder
    
    properties (Access = private)
        parameters
    end
    
    methods
        function obj = C8b10bOokEncoder(parameters)
            obj.parameters = parameters;
        end
        
        function params = getParameters(obj)
            params = obj.parameters;
        end
        
        function outputSignal = generateBaseBandSignal(obj, bits_info)
            if(mod(obj.parameters.resampleFactor,2) ~= 0)
                ME = MException('C8b10bOokEncoder:generateBaseBandSignal', ...
                    "Erro no 8b10b");
                throw(ME);
            end

            [c8b10bBits, RD_final_TX] = encoder8b10b(bits_info);

            samples = rectpulse(c8b10bBits, obj.parameters.resampleFactor);

            sampleRate = obj.parameters.txSampleRate;
            
            times = 0:1/sampleRate:(length(samples)-1)/sampleRate;
            outputSignal = Signal(samples, times, sampleRate);
        end
    end
end